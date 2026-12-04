import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DeviceInfoBattery") {
      registerBatteryChannel(messenger: registrar.messenger())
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
