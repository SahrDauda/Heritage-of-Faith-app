import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    configureAudioSessionForPlayback(activate: false)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    configureAudioSessionForPlayback(activate: false)

    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HofAudioSession") {
      let channel = FlutterMethodChannel(
        name: "com.hofchurch.app/audio_session",
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { [weak self] call, result in
        if call.method == "ensurePlaybackSession" {
          self?.configureAudioSessionForPlayback(activate: true)
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  /// Ensures iOS keeps audio active when backgrounded or when the screen locks.
  private func configureAudioSessionForPlayback(activate: Bool) {
    let session = AVAudioSession.sharedInstance()
    do {
      if session.category != .playback ||
        session.mode != .spokenAudio ||
        !session.categoryOptions.isEmpty
      {
        try session.setCategory(.playback, mode: .spokenAudio, options: [])
      }
      if activate {
        try session.setActive(true)
      }
    } catch {
      NSLog("HOF AVAudioSession setup failed: \(error.localizedDescription)")
    }
  }
}
