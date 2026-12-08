import Cocoa
import FlutterMacOS
import IOKit
import IOKit.ps
import Network

class MainFlutterWindow: NSWindow {
  /// Follows the network the system routes traffic through.
  private let connectionMonitor = NWPathMonitor()

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerBatteryChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerConnectionChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerUsageChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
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
  /// lib/app/modules/home/stores/battery_reader_native.dart).
  private func registerBatteryChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.psbskb.deviceinfo/battery", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "getBatteryInfo" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(MainFlutterWindow.readBatteryInfo())
    }
  }

  /// The internal battery as IOKit describes it, or nil on Macs without one.
  /// Health is an id such as "good", "fair" or "poor".
  private static func readBatteryInfo() -> [String: Any]? {
    let snapshot = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    let sources = IOPSCopyPowerSourcesList(snapshot).takeRetainedValue() as Array
    for source in sources {
      guard
        let description = IOPSGetPowerSourceDescription(snapshot, source)?
          .takeUnretainedValue() as? [String: Any],
        description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
        let current = description[kIOPSCurrentCapacityKey] as? Int,
        let max = description[kIOPSMaxCapacityKey] as? Int, max > 0
      else { continue }

      var info: [String: Any] = ["level": current * 100 / max]
      // Left out when on AC power but not charging, such as when full.
      if description[kIOPSIsChargingKey] as? Bool == true {
        info["isCharging"] = true
      } else if description[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue {
        info["isCharging"] = false
      }
      if let health = description[kIOPSBatteryHealthKey] as? String {
        info["health"] = health.lowercased().replacingOccurrences(of: " ", with: "_")
      }
      if let voltage = description[kIOPSVoltageKey] as? Int {
        info["voltageMv"] = voltage
      }
      return info
    }
    return nil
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
    // The sandbox hides other apps' processes; then there is only this one.
    let processes = allProcesses()
    info["processes"] = processes.count > 1 ? processes : [ownProcess()]
    info["allProcesses"] = processes.count > 1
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

  /// The busiest graphics card's load, 0–100, as its driver reports it in
  /// the I/O registry; nil when no driver does.
  private static func gpuPercent() -> Double? {
    var iterator: io_iterator_t = 0
    guard
      IOServiceGetMatchingServices(0, IOServiceMatching("IOAccelerator"), &iterator)
        == KERN_SUCCESS
    else { return nil }
    defer { IOObjectRelease(iterator) }

    var busiest: Double?
    while case let service = IOIteratorNext(iterator), service != 0 {
      defer { IOObjectRelease(service) }
      guard
        let statistics = IORegistryEntryCreateCFProperty(
          service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
          .takeRetainedValue() as? [String: Any],
        let load = statistics["Device Utilization %"] as? NSNumber
      else { continue }
      busiest = max(busiest ?? 0, min(load.doubleValue, 100))
    }
    return busiest
  }

  /// Every process the system lets this one look at, with the CPU time it
  /// has used and its resident memory.
  private static func allProcesses() -> [[String: Any]] {
    var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
    let found = Int(
      proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride)))
    guard found > 0 else { return [] }

    // Task times are in Mach time units, which are not nanoseconds on Apple
    // silicon.
    var timebase = mach_timebase_info_data_t()
    mach_timebase_info(&timebase)
    let nanosPerUnit = timebase.denom == 0 ? 1 : Double(timebase.numer) / Double(timebase.denom)

    var processes: [[String: Any]] = []
    for pid in pids.prefix(found) where pid > 0 {
      var task = proc_taskinfo()
      let size = Int32(MemoryLayout<proc_taskinfo>.stride)
      guard proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &task, size) == size else { continue }
      var nameBuffer = [CChar](repeating: 0, count: 256)
      guard proc_name(pid, &nameBuffer, UInt32(nameBuffer.count)) > 0 else { continue }
      let units = Double(task.pti_total_user) + Double(task.pti_total_system)
      processes.append([
        "pid": Int(pid),
        "name": String(cString: nameBuffer),
        "cpuMs": Int(units * nanosPerUnit / 1_000_000),
        "memoryBytes": Int(task.pti_resident_size),
      ])
    }
    return processes
  }
}
