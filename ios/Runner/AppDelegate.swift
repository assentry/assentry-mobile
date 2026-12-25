import ActivityKit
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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AssentryLivePlugin") {
      AssentryLivePlugin.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AssentryCallPlugin") {
      AssentryCallPlugin.register(with: registrar)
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

/// What's waiting on the person, in the Dynamic Island and on the lock screen (a Live Activity).
/// Dart says what's waiting; this starts, updates or ends the one activity. A tap on it opens
/// assentry://activity or assentry://profile, which comes back to Dart as "open".
class AssentryLivePlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  private let channel: FlutterMethodChannel
  private var pendingOpen: String?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "io.assentry.app/live", binaryMessenger: registrar.messenger())
    let instance = AssentryLivePlugin(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
    if #available(iOS 13.0, *) { registrar.addSceneDelegate(instance) }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "update":
      let a = call.arguments as? [String: Any] ?? [:]
      if #available(iOS 16.2, *) {
        LiveWaiting.update(
          total: a["total"] as? Int ?? 0,
          lines: a["lines"] as? [String] ?? [],
          opens: a["opens"] as? String ?? "activity"
        )
      }
      result(nil)
    case "end":
      if #available(iOS 16.2, *) { LiveWaiting.end() }
      result(nil)
    case "initialOpen":
      result(pendingOpen)
      pendingOpen = nil
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func take(_ contexts: Set<UIOpenURLContext>) -> Bool {
    guard let url = contexts.map(\.url).first(where: { $0.scheme == "assentry" }) else { return false }
    let place = url.host ?? "activity"
    pendingOpen = place
    channel.invokeMethod("open", arguments: place)
    return true
  }

  @available(iOS 13.0, *)
  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    take(URLContexts)
  }

  @available(iOS 13.0, *)
  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    guard let contexts = connectionOptions?.urlContexts else { return false }
    return take(contexts)
  }
}

/// The single "waiting" Live Activity: started when something waits, updated as it changes,
/// ended (at once) when nothing is waiting any more or the person signs out.
@available(iOS 16.2, *)
enum LiveWaiting {
  static func update(total: Int, lines: [String], opens: String) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    let state = WaitingAttributes.ContentState(total: total, lines: lines, opens: opens)
    let content = ActivityContent(state: state, staleDate: nil)
    let running = Activity<WaitingAttributes>.activities
    if let current = running.first {
      Task { await current.update(content) }
      // Never more than one.
      for extra in running.dropFirst() { Task { await extra.end(nil, dismissalPolicy: .immediate) } }
    } else {
      _ = try? Activity.request(attributes: WaitingAttributes(), content: content, pushType: nil)
    }
  }

  static func end() {
    for a in Activity<WaitingAttributes>.activities {
      Task { await a.end(nil, dismissalPolicy: .immediate) }
    }
  }
}
