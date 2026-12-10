import AVFoundation
import UIKit
import Flutter

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  private var pronunciation: AVAudioPlayer?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "little_lingo/pronunciation", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "play":
          guard let asset = call.arguments as? String,
                let path = Bundle.main.path(forResource: FlutterDartProject.lookupKey(forAsset: asset),
                                            ofType: nil) else {
            result(FlutterError(code: "missing_asset", message: "Audio asset not found.", details: nil))
            return
          }
          do {
            self?.pronunciation?.stop()
            let audio = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
            self?.pronunciation = audio
            result(audio.play() ? nil :
              FlutterError(code: "audio_error", message: "Playback failed.", details: nil))
          } catch {
            result(FlutterError(code: "audio_error", message: error.localizedDescription, details: nil))
          }
        case "stop":
          self?.pronunciation?.stop()
          self?.pronunciation = nil
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
