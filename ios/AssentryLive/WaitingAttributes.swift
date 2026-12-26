import ActivityKit
import AppIntents
import Foundation

/// The one thing waiting on the person, shown on the lock screen and in the
/// Dynamic Island. Shared by the app (which starts, updates and ends it) and
/// the Live Activity extension (which draws it).
///
/// One ask, not a tally. A card that said "3 things are waiting" left the
/// person no better off than the badge did: it could not say who was asking,
/// about which site, or how long was left, and there was nothing singular for
/// a button to answer. This carries the ask itself.
@available(iOS 16.1, *)
struct WaitingAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// Who is asking, already worded: "Your Claude agent".
    var agent: String
    /// The same agent in one word, for the row that shows the three parties:
    /// "Claude". A sentence does not fit between two rules.
    var agentShort: String
    /// The site's name, and its domain kept apart so the card can show both
    /// without either being the first thing cut.
    var site: String
    var domain: String
    /// The single line saying what is being asked.
    var headline: String
    /// When the ask was made, and when it lapses. The card counts down to the
    /// deadline by itself: no push, no app running, no update of any kind.
    var startedAt: Date
    var deadline: Date
    /// The waiting sign-in, so a button can answer this one and no other.
    var requestId: String
    /// Where a tap goes: "activity", "profile" or "overview".
    var opens: String
    /// Anything else waiting. Counted, never spelled out: this card is about
    /// one ask, and the rest is a reason to open the app, not to read here.
    var more: Int
    /// Nil for a sign-in. "setup" or "renew" when it is the agent's own
    /// permission that is missing, which the answers have to say differently.
    var ask: String? = nil
  }
}

/// Allow or Not now, pressed on the Live Activity itself.
///
/// A LiveActivityIntent runs in the app's process, launching it in the
/// background if it is not already up, so the answer can be sent without the
/// person being taken anywhere. iOS will not run it on a locked phone without
/// Face ID or the passcode first.
@available(iOS 17.0, *)
struct AnswerRequestIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Answer a waiting sign-in"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Request") var requestId: String
  @Parameter(title: "Answer") var answer: String

  init() {}
  init(requestId: String, answer: String) {
    self.requestId = requestId
    self.answer = answer
  }

  func perform() async throws -> some IntentResult {
    LiveAnswer.send(requestId: requestId, answer: answer)
    return .result()
  }
}

/// The hand-off from a press to the app's own code.
///
/// The press can arrive before Flutter is up, since answering may be the very
/// thing that launched the app, so anything that arrives early is kept until
/// there is somewhere to put it. This file is built into the app and the
/// extension alike; only the app ever sets a handler.
enum LiveAnswer {
  static var handler: ((String, String) -> Void)?
  private static var pending: [(String, String)] = []

  static func send(requestId: String, answer: String) {
    if let handler {
      handler(requestId, answer)
    } else {
      pending.append((requestId, answer))
    }
  }

  /// Called once the app can take them.
  static func drain() {
    guard let handler else { return }
    let waiting = pending
    pending = []
    for (id, answer) in waiting { handler(id, answer) }
  }
}
