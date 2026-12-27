import ActivityKit
import AVFoundation
import AudioToolbox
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
    // Before any push can arrive: a notification only shows the buttons of a
    // category the app has already registered.
    AssentryPushPlugin.registerRingActions()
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
/// until the person acts or closes it, and never for more than thirty seconds. Started by
/// the request screen, the lock screen card, and a sign-in ring that lands while the app is open.
enum RingPlayer {
  private static var player: AVAudioPlayer?

  private static var limit: DispatchWorkItem?

  private static var buzz: Timer?

  /// Starting it while it is already ringing changes nothing: the card and the
  /// notification announce the same sign-in, and it should not stutter.
  @discardableResult
  static func start(path: String, vibrate: Bool = true) -> Bool {
    if player?.isPlaying == true { return true }
    stop()
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, options: [.duckOthers])
    try? session.setActive(true)
    player = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
    player?.numberOfLoops = -1
    guard player?.play() == true else {
      stop()
      return false
    }
    // The phone buzzes along with the tone, for as long as it plays.
    if vibrate {
      AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
      buzz = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
      }
    }
    // Held here as well as in Dart, which may not be the one that started it.
    let end = DispatchWorkItem { stop() }
    limit = end
    DispatchQueue.main.asyncAfter(deadline: .now() + 30, execute: end)
    return true
  }

  static func stop() {
    limit?.cancel()
    limit = nil
    buzz?.invalidate()
    buzz = nil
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

  /// The ring's own buttons, so a sign-in can be answered from the lock
  /// screen, a banner or the list, without opening the app first.
  static let ringCategory = "assentry.ring"
  static let allowAction = "assentry.allow"
  static let declineAction = "assentry.decline"

  static func registerRingActions() {
    let allow = UNNotificationAction(
      identifier: allowAction,
      title: "Allow",
      // iOS refuses to run this until the phone is unlocked, asking for Face
      // ID or the passcode itself. Letting an agent into an account is not
      // something a stranger holding the phone should manage from the lock
      // screen, and this way the lock is the system's to enforce, not ours.
      options: [.authenticationRequired]
    )
    // No such guard on declining: refusing something by accident costs the
    // person nothing, and the agent can ask again.
    let notNow = UNNotificationAction(identifier: declineAction, title: "Not now", options: [])
    UNUserNotificationCenter.current().setNotificationCategories([
      UNNotificationCategory(
        identifier: ringCategory,
        actions: [allow, notNow],
        intentIdentifiers: [],
        options: []
      )
    ])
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
        let a = call.arguments as? [String: Any]
        if let path = a?["path"] as? String { RingPlayer.start(path: path, vibrate: a?["vibrate"] as? Bool ?? true) }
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
    #if DEBUG
      // For sending a test push by hand, from Apple's push console.
      NSLog("[assentry] push token %@", token)
    #endif
    channel.invokeMethod("token", arguments: token)
  }

  func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    NSLog("[push] couldn't register: \(error.localizedDescription)")
  }

  // Every notification arrives the same way, the ring included: the banner
  // the lock screen would have shown, and the same sound with it. A ring that
  // took over the screen when the app happened to be open made one event feel
  // like two different things depending on where the person was looking.
  // Tapping it opens the request, exactly as it does from the lock screen.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    // A sign-in ring arriving while the app is open is rung by us instead: ours
    // loops and stops on the answer, and the two must not play over each other.
    // If ours cannot start, the notification keeps its sound.
    let ring = notification.request.content.userInfo["assentry"] as? [String: Any]
    if ring?["type"] as? String == "ring", ring?["kind"] as? String == "site",
      let path = Bundle.main.path(forResource: "ring", ofType: "caf"),
      RingPlayer.start(path: path)
    {
      completionHandler([.banner, .list])
      return
    }
    completionHandler([.banner, .list, .sound])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    // Tapped or answered: either way the person has heard it.
    RingPlayer.stop()
    var info: [String: Any] = [:]
    for (k, v) in response.notification.request.content.userInfo {
      if let key = k as? String { info[key] = v }
    }
    // Which button, if any. A plain tap opens the request, as it always has.
    let pressed: String?
    switch response.actionIdentifier {
    case Self.allowAction: pressed = "allow"
    case Self.declineAction: pressed = "decline"
    default: pressed = nil
    }
    if let pressed { info["action"] = pressed }

    guard dartReady else {
      // Launched by the notification: Dart picks this up through initialTap,
      // button and all, as soon as it is running.
      pendingTap = info
      completionHandler()
      return
    }
    if pressed == nil {
      channel.invokeMethod("tap", arguments: info)
      completionHandler()
    } else {
      // A button has work to do - telling the service - so iOS is asked to
      // keep us alive until Dart says it is finished.
      channel.invokeMethod("tap", arguments: info) { _ in completionHandler() }
    }
  }
}

/// What's waiting on the person, in the Dynamic Island and on the lock screen (a Live Activity).
/// Dart says what's waiting; this starts, updates or ends the one activity. A tap on it opens
/// assentry://activity or assentry://profile, which comes back to Dart as "open".
class AssentryLivePlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  fileprivate let channel: FlutterMethodChannel
  private var pendingOpen: String?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "io.assentry.app/live", binaryMessenger: registrar.messenger())
    let instance = AssentryLivePlugin(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
    if #available(iOS 13.0, *) { registrar.addSceneDelegate(instance) }
    // A press on the card's own Allow or Not now. The intent runs here, in the
    // app, and hands the answer straight to Dart; anything pressed before
    // Flutter was up has been held and comes through now.
    LiveAnswer.handler = { [weak instance] requestId, answer in
      DispatchQueue.main.async {
        RingPlayer.stop()
        instance?.channel.invokeMethod("answer", arguments: ["requestId": requestId, "answer": answer])
      }
    }
    LiveAnswer.drain()
    instance.watchStartToken()
    instance.watchCards()
  }

  private var startToken: String?

  /// The address the service sends to when it wants the card put on a phone
  /// whose app is not running (iOS 17.2 and later).
  private func watchStartToken() {
    guard #available(iOS 17.2, *) else { return }
    Task { @MainActor [weak self] in
      for await data in Activity<WaitingAttributes>.pushToStartTokenUpdates {
        let token = data.map { String(format: "%02x", $0) }.joined()
        self?.startToken = token
        self?.channel.invokeMethod("startToken", arguments: token)
      }
    }
  }

  private var card: [String: String]?

  /// Each card has an address of its own, which the service needs to ring it.
  /// A card put up by a push wakes the app, and this is where it is picked up.
  private func watchCards() {
    guard #available(iOS 16.2, *) else { return }
    Task { @MainActor [weak self] in
      for activity in Activity<WaitingAttributes>.activities { self?.follow(activity) }
      for await activity in Activity<WaitingAttributes>.activityUpdates { self?.follow(activity) }
    }
  }

  @available(iOS 16.2, *)
  private func follow(_ activity: Activity<WaitingAttributes>) {
    Task { @MainActor [weak self] in
      for await data in activity.pushTokenUpdates {
        let token = data.map { String(format: "%02x", $0) }.joined()
        self?.card = ["token": token, "requestId": activity.content.state.requestId]
        // Dart registers again on this, and asks for the card along the way.
        self?.channel.invokeMethod("startToken", arguments: nil)
      }
    }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "card":
      result(card)
    case "update":
      let a = call.arguments as? [String: Any] ?? [:]
      // Whether this sign-in was already on the card - a push may have put it
      // there, and rung, while the app was closed.
      var onScreen = false
      if #available(iOS 16.2, *) {
        onScreen = Activity<WaitingAttributes>.activities.contains {
          $0.content.state.requestId == a["requestId"] as? String
        }
        let started = (a["startedAt"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) }
        let deadline = (a["deadline"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) }
        LiveWaiting.update(
          WaitingAttributes.ContentState(
            agent: a["agent"] as? String ?? "Your agent",
            agentShort: a["agentShort"] as? String ?? "Agent",
            site: a["site"] as? String ?? "",
            domain: a["domain"] as? String ?? "",
            headline: a["headline"] as? String ?? "",
            startedAt: started ?? Date(),
            deadline: deadline ?? Date().addingTimeInterval(600),
            requestId: a["requestId"] as? String ?? "",
            opens: a["opens"] as? String ?? "activity",
            more: a["more"] as? Int ?? 0,
            ask: a["ask"] as? String
          )
        )
      }
      result(onScreen)
    case "startToken":
      // The updates above don't repeat on every launch, so ask iOS for the one
      // it holds now as well.
      if startToken == nil, #available(iOS 17.2, *) {
        startToken = Activity<WaitingAttributes>.pushToStartToken?
          .map { String(format: "%02x", $0) }.joined()
      }
      result(startToken)
    case "end":
      if #available(iOS 16.2, *) { LiveWaiting.end() }
      result(nil)
    case "enabled":
      // iOS asks the person the first time a Live Activity is started, and
      // remembers a no. Without this the card simply never appears and the
      // app has no way of telling the person why.
      if #available(iOS 16.2, *) {
        result(ActivityAuthorizationInfo().areActivitiesEnabled)
      } else {
        result(false)
      }
    case "initialOpen":
      result(pendingOpen)
      pendingOpen = nil
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func take(_ contexts: Set<UIOpenURLContext>) -> Bool {
    guard let url = contexts.map(\.url).first(where: { $0.scheme == "assentry" }) else { return false }
    var place = url.host ?? "activity"
    // Renew or Set up, pressed on the card: which request comes with it.
    if place == "renew" { place = "renew/\(url.lastPathComponent)" }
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
  static func update(_ state: WaitingAttributes.ContentState) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    // Stale when the window shuts: after that the card is telling the person
    // something they can no longer act on, and iOS should dim it accordingly.
    let content = ActivityContent(state: state, staleDate: state.deadline)
    let running = Activity<WaitingAttributes>.activities
    if let current = running.first {
      Task { await current.update(content) }
      // Never more than one.
      for extra in running.dropFirst() { Task { await extra.end(nil, dismissalPolicy: .immediate) } }
    } else {
      do {
        _ = try Activity.request(attributes: WaitingAttributes(), content: content, pushType: .token)
        NSLog("[assentry] card started")
      } catch {
        // iOS may refuse one from the background; this is how we find out.
        NSLog("[assentry] card refused: %@", "\(error)")
      }
    }
  }

  static func end() {
    for a in Activity<WaitingAttributes>.activities {
      Task { await a.end(nil, dismissalPolicy: .immediate) }
    }
  }
}
