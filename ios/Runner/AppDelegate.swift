import Flutter
import Network
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Follows the network the system routes traffic through.
  private let connectionMonitor = NWPathMonitor()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DeviceInfoChannels") {
      registerBatteryChannel(messenger: registrar.messenger())
      registerConnectionChannel(messenger: registrar.messenger())
      registerUsageChannel(messenger: registrar.messenger())
    }
  }

  /// Answers `getConnection` on the app's connection channel (see
  /// lib/app/modules/home/stores/connection_reader_native.dart) with the
  /// kinds of network in use, such as ["wifi"]; empty when offline.
  private func registerConnectionChannel(messenger: FlutterBinaryMessenger) {
    connectionMonitor.start(queue: DispatchQueue(label: "com.psbskb.deviceinfo.connection"))
    let channel = FlutterMethodChannel(
      name: "com.psbskb.deviceinfo/connection", binaryMessenger: messenger)
    channel.setMethodCallHandler { [connectionMonitor] call, result in
      guard call.method == "getConnection" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let path = connectionMonitor.currentPath
      guard path.status == .satisfied else {
        result([String]())
        return
      }
      var types: [String] = []
      if path.usesInterfaceType(.wifi) { types.append("wifi") }
      if path.usesInterfaceType(.cellular) { types.append("mobile") }
      if path.usesInterfaceType(.wiredEthernet) { types.append("ethernet") }
      // VPN tunnels show up as "other".
      if path.usesInterfaceType(.other) { types.append("other") }
      result(types.isEmpty ? ["other"] : types)
    }
  }

  /// Answers `getUsage` on the app's usage channel (see
  /// lib/app/modules/home/stores/usage_reader_native.dart). The reading
  /// happens off the main thread.
  private func registerUsageChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.psbskb.deviceinfo/usage", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "getUsage" else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .utility).async {
        let usage = UsageReader.read()
        DispatchQueue.main.async { result(usage) }
      }
    }
  }

  /// Answers `getBatteryInfo` on the app's battery channel (see
  /// lib/app/modules/home/stores/battery_reader_native.dart). iOS reports the
  /// level and whether it is charging; health, voltage and charge stay null.
  private func registerBatteryChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.psbskb.deviceinfo/battery", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "getBatteryInfo" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let device = UIDevice.current
      device.isBatteryMonitoringEnabled = true
      // -1 when the level is unknown, as in the Simulator.
      guard device.batteryLevel >= 0 else {
        result(nil)
        return
      }
      var info: [String: Any] = ["level": Int((device.batteryLevel * 100).rounded())]
      // Left out when full and plugged in, or unknown.
      switch device.batteryState {
      case .charging: info["isCharging"] = true
      case .unplugged: info["isCharging"] = false
      default: break
      }
      result(info)
    }
  }
}

/// Reads CPU, GPU, memory, storage and app usage for the usage tab, as the
/// map lib/app/modules/home/stores/usage.dart describes.
private enum UsageReader {
  static func read() -> [String: Any] {
    var info: [String: Any] = [:]
    if let (busy, total) = cpuTicks() {
      info["cpuBusy"] = busy
      info["cpuTotal"] = total
    }
    if let gpu = gpuPercent() {
      info["gpuPercent"] = gpu
    }
    if let (total, available) = memory() {
      info["memoryTotalBytes"] = total
      info["memoryAvailableBytes"] = available
    }
    if let volume = volume() {
      info["volumes"] = [volume]
    }
    // iOS only lets an app see its own process.
    info["processes"] = [ownProcess()]
    info["allProcesses"] = false
    return info
  }

  /// Ticks all cores spent working and in total since boot.
  private static func cpuTicks() -> (busy: Int, total: Int)? {
    var load = host_cpu_load_info()
    var count = mach_msg_type_number_t(
      MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
    let status = withUnsafeMutablePointer(to: &load) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
      }
    }
    guard status == KERN_SUCCESS else { return nil }
    // In the order of CPU_STATE_USER, _SYSTEM, _IDLE and _NICE.
    let (user, system, idle, nice) = load.cpu_ticks
    let busy = Int(user) + Int(system) + Int(nice)
    return (busy, busy + Int(idle))
  }

  /// Memory in total and still available. "In use" is what Activity Monitor
  /// counts: app memory, wired memory and compressed memory.
  private static func memory() -> (total: Int, available: Int)? {
    var stats = vm_statistics64()
    var count = mach_msg_type_number_t(
      MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
    let status = withUnsafeMutablePointer(to: &stats) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
      }
    }
    guard status == KERN_SUCCESS else { return nil }
    var pageSize: vm_size_t = 0
    host_page_size(mach_host_self(), &pageSize)

    let total = Int(ProcessInfo.processInfo.physicalMemory)
    let usedPages =
      Int(stats.internal_page_count) - Int(stats.purgeable_count)
      + Int(stats.wire_count) + Int(stats.compressor_page_count)
    let used = min(max(usedPages, 0) * Int(pageSize), total)
    return (total, total - used)
  }

  /// The disk the app's data is on.
  private static func volume() -> [String: Any]? {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    guard
      let values = try? home.resourceValues(forKeys: [
        .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
      ]),
      let total = values.volumeTotalCapacity,
      let free = values.volumeAvailableCapacityForImportantUsage
    else { return nil }
    return ["totalBytes": total, "freeBytes": Int(free)]
  }

  /// This app's own process.
  private static func ownProcess() -> [String: Any] {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    let cpuMs =
      (usage.ru_utime.tv_sec + usage.ru_stime.tv_sec) * 1000
      + Int(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1000

    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(
      MemoryLayout<task_vm_info_data_t>.stride / MemoryLayout<integer_t>.stride)
    let status = withUnsafeMutablePointer(to: &info) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
      }
    }
    let bundle = Bundle.main
    let name =
      bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
      ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
      ?? ProcessInfo.processInfo.processName
    return [
      "pid": Int(ProcessInfo.processInfo.processIdentifier),
      "name": name,
      "cpuMs": cpuMs,
      "memoryBytes": status == KERN_SUCCESS ? Int(info.phys_footprint) : 0,
    ]
  }

  /// iOS does not tell apps the GPU load.
  private static func gpuPercent() -> Double? { nil }
}
