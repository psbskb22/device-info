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
