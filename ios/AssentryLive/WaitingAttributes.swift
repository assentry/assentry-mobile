import ActivityKit
import Foundation

/// What's waiting on the person, shown in the Dynamic Island and on the lock screen.
/// Shared by the app (which starts, updates and ends it) and the Live Activity extension (which draws it).
@available(iOS 16.1, *)
struct WaitingAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// Everything waiting, for the small count in the island.
    var total: Int
    /// One line per kind, worded as on the app's Overview ("1 site is waiting for you").
    var lines: [String]
    /// Where a tap goes: "activity" (sites waiting) or "profile" (details needing attention).
    var opens: String
  }
}
