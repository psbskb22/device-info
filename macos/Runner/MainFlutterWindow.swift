import Cocoa
import FlutterMacOS
import IOKit.ps

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerBatteryChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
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
