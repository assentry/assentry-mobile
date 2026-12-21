import Flutter
import PushKit
import UIKit
import UserNotifications
import flutter_callkit_incoming

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, PKPushRegistryDelegate {
  private var voipRegistry: PKPushRegistry?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self

    // Rings arrive as VoIP pushes. Only the Assentry service sends them, and only when an
    // agent is still waiting on the person and their own rules allow ringing.
    let registry = PKPushRegistry(queue: DispatchQueue.main)
    registry.delegate = self
    registry.desiredPushTypes = [.voIP]
    voipRegistry = registry

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AssentryPushPlugin") {
      AssentryPushPlugin.register(with: registrar)
    }
  }

  // MARK: PushKit

  func pushRegistry(_ registry: PKPushRegistry, didUpdate credentials: PKPushCredentials, for type: PKPushType) {
    let token = credentials.token.map { String(format: "%02x", $0) }.joined()
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP(token)
  }

  func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.setDevicePushTokenVoIP("")
  }

  /// iOS requires every VoIP push to show a call at once, so this reports it to CallKit straight away.
  func pushRegistry(
    _ registry: PKPushRegistry,
    didReceiveIncomingPushWith payload: PKPushPayload,
    for type: PKPushType,
    completion: @escaping () -> Void
  ) {
    let ring = payload.dictionaryPayload["ring"] as? [String: Any] ?? [:]
    let agent = ring["agentName"] as? String ?? "Your agent"
    let title = ring["title"] as? String ?? "Your agent needs you"
    let data = flutter_callkit_incoming.Data(id: UUID().uuidString, nameCaller: agent, handle: title, type: 0)
    data.appName = "Assentry"
    data.extra = ring as NSDictionary
    data.duration = 45000
    data.supportsVideo = false
    data.supportsDTMF = false
    data.supportsHolding = false
    data.supportsGrouping = false
    data.includesCallsInRecents = false
    data.isShowMissedCallNotification = false
    SwiftFlutterCallkitIncomingPlugin.sharedInstance?.showCallkitIncoming(data, fromPushKit: true) {
      completion()
    }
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

  // Show notifications as banners while the app is open too.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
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
