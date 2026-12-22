import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AssentryPushPlugin") {
      AssentryPushPlugin.register(with: registrar)
    }
  }
}

/// Plays the ring while the request is on screen: on a loop, even with the phone on silent,
/// until the person acts or closes it. Only the app's own request screen starts it.
enum RingPlayer {
  private static var player: AVAudioPlayer?

  static func start(path: String) {
    stop()
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, options: [.duckOthers])
    try? session.setActive(true)
    player = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
    player?.numberOfLoops = -1
    player?.play()
  }

  static func stop() {
    guard player != nil else { return }
    player?.stop()
    player = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}

/// The push bridge for Dart: the notification permission, the push address, and taps.
/// It can't send or start anything; it only listens.
class AssentryPushPlugin: NSObject, FlutterPlugin {
  private static var shared: AssentryPushPlugin?
  private let channel: FlutterMethodChannel
  private var pendingTap: [String: Any]?
  private var dartReady = false

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "io.assentry.app/push", binaryMessenger: registrar.messenger())
    let instance = AssentryPushPlugin(channel: channel)
    shared = instance
    registrar.addMethodCallDelegate(instance, channel: channel)
    registrar.addApplicationDelegate(instance)

    let ring = FlutterMethodChannel(name: "io.assentry.app/ring", binaryMessenger: registrar.messenger())
    ring.setMethodCallHandler { call, result in
      switch call.method {
      case "start":
        if let path = (call.arguments as? [String: Any])?["path"] as? String { RingPlayer.start(path: path) }
        result(nil)
      case "stop":
        RingPlayer.stop()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    switch call.method {
    case "status":
      center.getNotificationSettings { settings in
        let s: String
        switch settings.authorizationStatus {
        case .authorized, .ephemeral: s = "authorized"
        case .provisional: s = "provisional"
        case .denied: s = "denied"
        default: s = "notDetermined"
        }
        DispatchQueue.main.async { result(s) }
      }
    case "permission":
      center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
        DispatchQueue.main.async {
          if granted { UIApplication.shared.registerForRemoteNotifications() }
          result(granted)
        }
      }
    case "register":
      UIApplication.shared.registerForRemoteNotifications()
      result(nil)
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    case "initialTap":
      dartReady = true
      result(pendingTap)
      pendingTap = nil
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Foundation.Data) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    channel.invokeMethod("token", arguments: token)
  }

  func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    NSLog("[push] couldn't register: \(error.localizedDescription)")
  }

  // While the app is open: a ring goes straight to the full-screen request (which rings);
  // other notifications show as banners.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let info = notification.request.content.userInfo
    let type = (info["assentry"] as? [String: Any])?["type"] as? String
    if type == "ring" && dartReady {
      var payload: [String: Any] = [:]
      for (k, v) in info {
        if let key = k as? String { payload[key] = v }
      }
      channel.invokeMethod("ring", arguments: payload)
      completionHandler([])
      return
    }
    completionHandler([.banner, .list, .sound])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    var info: [String: Any] = [:]
    for (k, v) in response.notification.request.content.userInfo {
      if let key = k as? String { info[key] = v }
    }
    if dartReady {
      channel.invokeMethod("tap", arguments: info)
    } else {
      pendingTap = info
    }
    completionHandler()
  }
}
