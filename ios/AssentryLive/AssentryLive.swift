import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct AssentryLiveBundle: WidgetBundle {
  var body: some Widget {
    WaitingLiveActivity()
  }
}

private let navy = Color(red: 0x15 / 255.0, green: 0x29 / 255.0, blue: 0x3D / 255.0)
private let deepNavy = Color(red: 0x0C / 255.0, green: 0x18 / 255.0, blue: 0x27 / 255.0)
private let amber = Color(red: 0xF5 / 255.0, green: 0x9E / 255.0, blue: 0x0B / 255.0)

/// The waiting sign-in, on the lock screen and in the Dynamic Island.
///
/// The whole card is drawn at once, buttons included: a Live Activity is not a
/// notification, so there is nothing to unfold and nothing to press first. The
/// person looks at a dark phone and can answer from there.
///
/// Assentry only shows what is being asked and counts down the window it has
/// to be answered in. It never decides anything itself.
struct WaitingLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WaitingAttributes.self) { context in
      LockScreenCard(state: context.state, expired: isExpired(context))
        .activityBackgroundTint(deepNavy)
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.bottom) {
          // The same card as the lock screen's, only closer set: the camera
          // takes the top of the island, so there is less height to draw in.
          CardBody(state: context.state, expired: isExpired(context), tight: true)
            .padding(.horizontal, 4)
        }
      } compactLeading: {
        MarkBadge(size: 18)
      } compactTrailing: {
        // The pill is a glance, and the one fact worth a glance is how long
        // is left to answer.
        Countdown(state: context.state, font: .caption2)
      } minimal: {
        MarkBadge(size: 18)
      }
      .widgetURL(URL(string: "assentry://\(context.state.opens)"))
      .keylineTint(amber)
      .contentMargins(.bottom, 16, for: .expanded)
    }
  }
}

/// The whole name, for the places with width to carry it: the lock screen card
/// and the expanded island. It is the name people recognise, and a card that
/// asks to let something into an account should say plainly whose card it is.
///
/// Drawn from its own small images, as the mark is: a widget extension is
/// given very little memory and a full-size picture simply does not appear.
private struct Wordmark: View {
  var height: CGFloat
  var body: some View {
    Image("Wordmark")
      .resizable().renderingMode(.template).scaledToFit()
      .frame(height: height)
      .foregroundStyle(.white)
  }
}

/// The mark on its own tile, for the compact pill and the minimal island only.
/// There is about sixteen points of width there, and the wordmark is nearly
/// four times as wide as it is tall: the name would be illegible or cropped,
/// so the mark stands in for it.
private struct MarkBadge: View {
  var size: CGFloat
  var body: some View {
    Image("Mark")
      .resizable().renderingMode(.template).scaledToFit()
      .frame(width: size * 0.62, height: size * 0.62)
      .foregroundStyle(amber)
      .frame(width: size, height: size)
      .background(amber.opacity(0.16), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
  }
}

/// The time left, drawn by the system from the two dates alone. It keeps
/// counting with nothing running and no push: the phone can be face down in a
/// pocket and the number is still right when it is picked up.
private struct Countdown: View {
  let state: WaitingAttributes.ContentState
  var font: Font
  var body: some View {
    // The interval form, not Text(date, style: .timer): that one renders
    // "9 minutes", rounded to the whole minute and spelled out, which is not
    // a countdown at all. This one is minutes and seconds, and the system
    // ticks it down itself.
    Text(timerInterval: state.startedAt...state.deadline, countsDown: true)
      .font(font.weight(.semibold).monospacedDigit())
      .foregroundStyle(amber)
      .multilineTextAlignment(.trailing)
      .frame(maxWidth: 54)
  }
}

/// One leg of the journey from the agent to the site: three chevrons, bright
/// at the front and fading behind, so the eye reads them as a direction.
///
/// They do not move, and cannot. A Live Activity has no render loop - it draws
/// snapshots - so a widget cannot run a looping animation at all. The only
/// things that move without an update are the system's timer views, and those
/// are by definition a function of time. An app-driven animation would need an
/// update per frame and would stop the moment the app was not running, which
/// is exactly when this card is worth having.
private struct Chevrons: View {
  var body: some View {
    HStack(spacing: 1) {
      Image(systemName: "chevron.right").opacity(0.3)
      Image(systemName: "chevron.right").opacity(0.6)
      Image(systemName: "chevron.right").opacity(1)
    }
    .font(.system(size: 9, weight: .black))
    .foregroundStyle(amber)
  }
}

/// Who is asking, who is being asked, and Assentry standing between them.
/// The card's first job is to say that this is a request passing through, not
/// a message from a website.
private struct Flow: View {
  let state: WaitingAttributes.ContentState
  var body: some View {
    HStack(spacing: 6) {
      Text(state.agentShort)
        .font(.caption2.weight(.bold))
        .foregroundStyle(.white.opacity(0.85))
        .lineLimit(1)
        .fixedSize()
      Spacer(minLength: 2)
      Chevrons()
      Spacer(minLength: 2)
      Wordmark(height: 13).fixedSize()
      Spacer(minLength: 2)
      Chevrons()
      Spacer(minLength: 2)
      Text(state.site)
        .font(.caption2.weight(.bold))
        .foregroundStyle(.white.opacity(0.85))
        .lineLimit(1)
        .fixedSize()
    }
  }
}

/// The clock: bold amber digits across the middle of the card, with nothing
/// drawn behind them. It is the only thing here that is running out, and it
/// needs no box to say so.
///
/// On a dimmed always-on screen iOS hides a countdown's seconds and draws
/// "8:--", with no setting to stop it. So while dimmed the card says when the
/// time runs out instead, which stays true without being redrawn. "Expires at"
/// sits above it, so it can't be taken for the time now. Two lines either way,
/// so nothing else moves when the screen dims or wakes.
private struct TimeBadge: View {
  let state: WaitingAttributes.ContentState
  var tight = false
  @Environment(\.isLuminanceReduced) private var dimmed

  private func label(_ text: String) -> some View {
    Text(text)
      .font(.system(size: 10, weight: .semibold))
      .foregroundStyle(.white.opacity(0.5))
      .lineLimit(1)
  }

  var body: some View {
    VStack(spacing: 0) {
      if dimmed { label("Expires at") }
      Group {
        if dimmed {
          Text(state.deadline, style: .time)
        } else {
          Text(timerInterval: state.startedAt...state.deadline, countsDown: true)
        }
      }
      .font(.system(tight ? .title3 : .title2, design: .rounded).weight(.heavy).monospacedDigit())
      .foregroundStyle(amber)
      .lineLimit(1)
      .multilineTextAlignment(.center)
      if !dimmed { label("minutes remaining") }
    }
    .frame(maxWidth: .infinity, alignment: .center)
  }
}

/// Allow and Not now, drawn on the card itself. Before iOS 17 a Live Activity
/// cannot carry a button at all, so it says where to go rather than showing
/// something that would do nothing.
private struct Answers: View {
  let state: WaitingAttributes.ContentState
  var tight = false
  private var inset: CGFloat { tight ? 5 : 7 }
  /// Narrower on the island, where full-width buttons crowd its curved edge.
  private var width: CGFloat { tight ? 112 : .infinity }

  private func primary(_ title: String) -> some View {
    Text(title)
      .font(.subheadline.weight(.bold))
      .foregroundStyle(deepNavy)
      .frame(maxWidth: width)
      .padding(.vertical, inset)
      .background(amber, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
  }

  var body: some View {
    if #available(iOS 17.0, *) {
      HStack(spacing: tight ? 32 : 9) {
        Button(intent: AnswerRequestIntent(
          requestId: state.requestId,
          answer: state.ask == nil ? "decline" : "decline-permission"
        )) {
          Text("Not now")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.9))
            .frame(maxWidth: width)
            .padding(.vertical, inset)
            .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)

        // A permission needs a length of time chosen, so it opens the app
        // rather than pretending one press could finish it.
        if let ask = state.ask, let url = URL(string: "assentry://renew/\(state.requestId)") {
          Link(destination: url) { primary(ask == "setup" ? "Set up" : "Renew") }
        } else {
          Button(intent: AnswerRequestIntent(requestId: state.requestId, answer: "allow")) {
            primary("Allow")
          }
          .buttonStyle(.plain)
        }
      }
      .frame(maxWidth: .infinity)
    } else {
      Text("Open Assentry to answer")
        .font(.footnote.weight(.medium))
        .foregroundStyle(.white.opacity(0.6))
    }
  }
}

/// Past the time it can be answered in. iOS redraws the card at its stale
/// date, which is the deadline, with no push and nothing running.
private func isExpired(_ context: ActivityViewContext<WaitingAttributes>) -> Bool {
  context.isStale || context.state.deadline <= Date()
}

/// Where the clock and the two answers were: neither means anything now.
private struct Expired: View {
  var body: some View {
    Text("Expired")
      .font(.system(.title3, design: .rounded).weight(.heavy))
      .foregroundStyle(.white.opacity(0.55))
      .frame(maxWidth: .infinity)
      .padding(.vertical, 10)
  }
}

/// The card itself, the one template every place that has room for it draws:
/// the lock screen and the expanded Dynamic Island. A change to what is on it
/// is made here and shows in both.
private struct CardBody: View {
  let state: WaitingAttributes.ContentState
  let expired: Bool
  /// Closer set, for where there is less height. Same rows, same order.
  var tight = false

  var body: some View {
    // Seven things in a card of about a hundred and sixty points, so every
    // gap is counted. The name on its own line, the agent under it, the ask,
    // then the line with the clock beneath it, then the two answers.
    VStack(alignment: .leading, spacing: tight ? 1 : 7) {
      Flow(state: state)
      Text(state.agent)
        .font(.caption2.weight(.medium))
        .foregroundStyle(.white.opacity(0.55))
        .lineLimit(1)
        .truncationMode(.tail)
      Text(state.headline)
        .font(.system(tight ? .footnote : .subheadline, design: .rounded).weight(.bold))
        .foregroundStyle(.white)
        // One line, shrunk to fit: a second one pushes the card past the
        // height iOS allows and both its ends are cut off.
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        // Full height always: it gives way in width only, never in size to
        // make room for the rows around it.
        .fixedSize(horizontal: false, vertical: true)
      if expired {
        Expired()
      } else {
        TimeBadge(state: state, tight: tight)
        Answers(state: state, tight: tight)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct LockScreenCard: View {
  let state: WaitingAttributes.ContentState
  let expired: Bool

  var body: some View {
    CardBody(state: state, expired: expired)
    .padding(.horizontal, 15)
    .padding(.vertical, 12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      LinearGradient(
        colors: [navy, deepNavy],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
      .overlay(alignment: .topTrailing) {
        Circle()
          .fill(amber.opacity(0.13))
          .frame(width: 130, height: 130)
          .blur(radius: 48)
          .offset(x: 40, y: -46)
      }
    )
    // Only the card's own chrome opens the app. A tap must not land on a
    // button by accident, and the buttons are the point of the card.
    .widgetURL(URL(string: "assentry://\(state.opens)"))
  }
}
