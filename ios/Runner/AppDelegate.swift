import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let reminderPrefix = "hof_reminder_"
  private var notificationChannel: FlutterMethodChannel?
  private var initialNotificationPayload: String?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    configureAudioSessionForPlayback(activate: false)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    configureAudioSessionForPlayback(activate: false)

    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HofAudioSession") {
      let audioChannel = FlutterMethodChannel(
        name: "com.hofchurch.app/audio_session",
        binaryMessenger: registrar.messenger()
      )
      audioChannel.setMethodCallHandler { [weak self] call, result in
        if call.method == "ensurePlaybackSession" {
          self?.configureAudioSessionForPlayback(activate: true)
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }

    if let notifRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "HofNotifications") {
      let channel = FlutterMethodChannel(
        name: "com.hofchurch.app/notifications",
        binaryMessenger: notifRegistrar.messenger()
      )
      notificationChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        self?.handleNotificationCall(call, result: result)
      }
    }
  }

  private func handleNotificationCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    switch call.method {
    case "requestPermission":
      center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
        DispatchQueue.main.async {
          result(granted)
        }
      }

    case "hasPermission":
      center.getNotificationSettings { settings in
        let allowed = settings.authorizationStatus == .authorized ||
          settings.authorizationStatus == .provisional ||
          settings.authorizationStatus == .ephemeral
        DispatchQueue.main.async {
          result(allowed)
        }
      }

    case "getPermissionStatus":
      center.getNotificationSettings { settings in
        let status: String
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
          status = "granted"
        case .denied:
          status = "denied"
        case .notDetermined:
          status = "notDetermined"
        @unknown default:
          status = "notDetermined"
        }
        DispatchQueue.main.async {
          result(status)
        }
      }

    case "openNotificationSettings":
      DispatchQueue.main.async {
        let targetUrlString: String
        if #available(iOS 16.0, *) {
          targetUrlString = UIApplication.openNotificationSettingsURLString
        } else {
          targetUrlString = UIApplication.openSettingsURLString
        }
        guard let url = URL(string: targetUrlString) else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { opened in
          result(opened)
        }
      }

    case "consumeInitialPayload":
      let payload = initialNotificationPayload
      initialNotificationPayload = nil
      result(payload)

    case "showNow":
      guard let args = call.arguments as? [String: Any],
            let id = args["id"] as? Int,
            let title = args["title"] as? String,
            let body = args["body"] as? String else {
        result(nil)
        return
      }
      let content = UNMutableNotificationContent()
      content.title = title
      content.body = body
      content.sound = .default
      if let payload = args["payload"] as? String {
        content.userInfo = ["payload": payload]
      }
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
      let req = UNNotificationRequest(
        identifier: "hof_instant_\(id)",
        content: content,
        trigger: trigger
      )
      center.add(req) { _ in
        DispatchQueue.main.async { result(nil) }
      }

    case "syncScheduledReminders":
      let rawList = (call.arguments as? [String: Any])?["reminders"] as? [[String: Any]] ?? []
      center.getPendingNotificationRequests { pending in
        let staleIds = pending
          .map { $0.identifier }
          .filter { $0.hasPrefix(Self.reminderPrefix) }
        if !staleIds.isEmpty {
          center.removePendingNotificationRequests(withIdentifiers: staleIds)
        }

        let now = Date()
        for item in rawList {
          guard let id = item["id"] as? Int,
                let title = item["title"] as? String,
                let body = item["body"] as? String,
                let millis = item["triggerAtMillis"] as? Int64 else { continue }
          let fireDate = Date(timeIntervalSince1970: TimeInterval(millis) / 1000.0)
          if fireDate <= now { continue }

          let content = UNMutableNotificationContent()
          content.title = title
          content.body = body
          content.sound = .default
          if let payload = item["payload"] as? String {
            content.userInfo = ["payload": payload]
          }
          let comps = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: fireDate
          )
          let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
          let req = UNNotificationRequest(
            identifier: "\(Self.reminderPrefix)\(id)",
            content: content,
            trigger: trigger
          )
          center.add(req, withCompletionHandler: nil)
        }

        DispatchQueue.main.async { result(nil) }
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .list, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let payload = response.notification.request.content.userInfo["payload"] as? String
    if let payload = payload {
      DispatchQueue.main.async { [weak self] in
        if let channel = self?.notificationChannel {
          channel.invokeMethod("onNotificationTap", arguments: payload)
        } else {
          self?.initialNotificationPayload = payload
        }
      }
      completionHandler()
    } else {
      super.userNotificationCenter(
        center,
        didReceive: response,
        withCompletionHandler: completionHandler
      )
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
