import Flutter
import UIKit

final class AppIconPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "genga/app_icon", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(AppIconPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "current":
      result(UIApplication.shared.alternateIconName)
    case "set":
      set(call.arguments as? String, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func set(_ name: String?, result: @escaping FlutterResult) {
    let app = UIApplication.shared
    guard app.supportsAlternateIcons else {
      result(FlutterError(code: "unsupported", message: "Alternate icons are not supported", details: nil))
      return
    }
    app.setAlternateIconName(name) { error in
      // The iOS 26 simulator swaps the icon but then fails to show the system
      // alert and reports that as an error, so trust the resulting icon name.
      if let error, app.alternateIconName != name {
        result(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
      } else {
        result(nil)
      }
    }
  }
}
