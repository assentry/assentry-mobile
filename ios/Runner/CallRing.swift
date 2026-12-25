import CallKit
import Flutter
import PushKit
import UIKit

/// A ring as iPhone's own incoming call.
///
/// A notification cannot take over a locked phone; only a call can. The service
/// sends a VoIP push, which iPhone delivers even when the app is closed, and
/// PushKit wakes this code to report a call. CallKit then shows the full-screen
/// incoming call, over the lock screen, ringing.
///
/// iPhone holds this to a hard bargain: every VoIP push MUST report a call
/// before the completion handler returns, or the app is killed and, after a few
/// of those, VoIP pushes stop being delivered at all. So this reports one every
/// time, with no condition in front of it, and decides what to do afterwards.
///
/// Answering is the only thing that acts. Declining dismisses the call and
/// leaves the request waiting in the app: a ring arriving on a locked phone in
/// a pocket is too easy to refuse by accident, and refusing an agent is not
/// something to do without meaning to.
class AssentryCallPlugin: NSObject, FlutterPlugin {
  private static var shared: AssentryCallPlugin?
  private let channel: FlutterMethodChannel
  private var registry: PKPushRegistry?
  private let provider: CXProvider
  /// The calls on screen, by the id the service gave the ring.
  private var calls: [String: UUID] = [:]
  private var payloads: [UUID: [String: Any]] = [:]

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    let config = CXProviderConfiguration()
    config.supportsVideo = false
    config.maximumCallGroups = 1
    config.maximumCallsPerCallGroup = 1
    config.supportedHandleTypes = [.generic]
    // An approval is not a phone call: it has no business in the Phone app's
    // recents, and the person can't call it back.
    config.includesCallsInRecents = false
    config.ringtoneSound = "ring.caf"
    provider = CXProvider(configuration: config)
    super.init()
    provider.setDelegate(self, queue: nil)
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "io.assentry.app/call", binaryMessenger: registrar.messenger())
    let instance = AssentryCallPlugin(channel: channel)
    shared = instance
    registrar.addMethodCallDelegate(instance, channel: channel)
    instance.startRegistry()
  }

  /// Asks for the VoIP address. This needs no permission from the person: it is
  /// the notification permission that decides whether a call may ring.
  private func startRegistry() {
    let registry = PKPushRegistry(queue: .main)
    registry.delegate = self
    registry.desiredPushTypes = [.voIP]
    self.registry = registry
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "end":
      // The person answered in the app, or the ask ran out: take the call off
      // the screen. Ending one that was never there is not an error.
      if let id = (call.arguments as? [String: Any])?["id"] as? String {
        end(ringId: id, reason: .remoteEnded)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func end(ringId: String, reason: CXCallEndedReason) {
    guard let uuid = calls.removeValue(forKey: ringId) else { return }
    payloads.removeValue(forKey: uuid)
    provider.reportCall(with: uuid, endedAt: Date(), reason: reason)
  }
}

// MARK: - The VoIP address and the pushes that come to it

extension AssentryCallPlugin: PKPushRegistryDelegate {
  func pushRegistry(_ registry: PKPushRegistry, didUpdate pushCredentials: PKPushCredentials, for type: PKPushType) {
    guard type == .voIP else { return }
    let token = pushCredentials.token.map { String(format: "%02x", $0) }.joined()
    channel.invokeMethod("voipToken", arguments: token)
  }

  func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
    guard type == .voIP else { return }
    channel.invokeMethod("voipToken", arguments: nil)
  }

  func pushRegistry(
    _ registry: PKPushRegistry,
    didReceiveIncomingPushWith payload: PKPushPayload,
    for type: PKPushType,
    completion: @escaping () -> Void
  ) {
    guard type == .voIP else {
      completion()
      return
    }
    var info: [String: Any] = [:]
    for (k, v) in payload.dictionaryPayload {
      if let key = k as? String { info[key] = v }
    }
    let a = info["assentry"] as? [String: Any] ?? [:]
    let ringId = a["id"] as? String ?? UUID().uuidString
    let caller = a["agentName"] as? String ?? "Your agent"
    let subject = a["title"] as? String ?? "Something needs you"

    let uuid = UUID()
    calls[ringId] = uuid
    payloads[uuid] = info

    let update = CXCallUpdate()
    update.remoteHandle = CXHandle(type: .generic, value: caller)
    update.localizedCallerName = subject
    update.hasVideo = false
    update.supportsHolding = false
    update.supportsGrouping = false
    update.supportsUngrouping = false
    update.supportsDTMF = false

    // Reported first and unconditionally: the bargain with iPhone is that a
    // VoIP push always becomes a call.
    provider.reportNewIncomingCall(with: uuid, update: update) { _ in
      completion()
    }
  }
}

// MARK: - What the person does with the call

extension AssentryCallPlugin: CXProviderDelegate {
  func providerDidReset(_ provider: CXProvider) {
    calls.removeAll()
    payloads.removeAll()
  }

  func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
    action.fulfill()
    let info = payloads[action.callUUID]
    // There is no call to stay in. Answering means: show the request. Ending it
    // here is what takes the call screen away and leaves the app in front.
    provider.reportCall(with: action.callUUID, endedAt: Date(), reason: .answeredElsewhere)
    payloads.removeValue(forKey: action.callUUID)
    calls = calls.filter { $0.value != action.callUUID }
    if let info { channel.invokeMethod("answer", arguments: info) }
  }

  func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
    action.fulfill()
    payloads.removeValue(forKey: action.callUUID)
    calls = calls.filter { $0.value != action.callUUID }
    // Nothing is told to the service: the request stays waiting in the app.
  }
}
