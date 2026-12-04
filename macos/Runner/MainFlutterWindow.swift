import Cocoa
import FlutterMacOS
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
