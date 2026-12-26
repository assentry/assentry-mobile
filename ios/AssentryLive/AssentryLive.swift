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
      LockScreenCard(state: context.state)
        .activityBackgroundTint(deepNavy)
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Wordmark(height: 13)
            .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Countdown(state: context.state, font: .subheadline)
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 11) {
            Whose(state: context.state)
            Headline(state: context.state)
            Meter(state: context.state)
            Answers(state: context.state)
          }
          .padding(.horizontal, 4)
          .padding(.top, 4)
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
      .foregroundStyle(.white.opacity(0.9))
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

/// Who is asking, and the domain they are asking about. The domain is set in
/// its own chip rather than run into the sentence: it is the fact a person
/// should be able to check at a glance without reading a line of prose.
private struct Whose: View {
  let state: WaitingAttributes.ContentState
  var body: some View {
    HStack(spacing: 7) {
      Text(state.agent)
        .font(.footnote.weight(.medium))
        .foregroundStyle(.white.opacity(0.72))
        .lineLimit(1)
      Spacer(minLength: 6)
      DomainChip(domain: state.domain)
    }
  }
}

/// The domain, set apart in its own chip rather than run into a sentence: it
/// is the fact a person should be able to check at a glance, without reading.
private struct DomainChip: View {
  let domain: String
  var body: some View {
    Text(domain)
      .font(.caption2.weight(.medium).monospaced())
      .foregroundStyle(.white.opacity(0.75))
      .lineLimit(1)
      .truncationMode(.head)
      .padding(.horizontal, 7)
      .padding(.vertical, 3)
      .background(.white.opacity(0.1), in: Capsule())
  }
}

private struct Headline: View {
  let state: WaitingAttributes.ContentState
  var body: some View {
    Text(state.headline)
      .font(.system(.title3, design: .rounded).weight(.bold))
      .foregroundStyle(.white)
      .lineLimit(2)
      .minimumScaleFactor(0.8)
      .fixedSize(horizontal: false, vertical: true)
  }
}

/// The time left, drawn by the system from the two dates alone. It keeps
/// counting with nothing running and no push: the phone can be face down in a
/// pocket and the number is still right when it is picked up.
private struct Countdown: View {
  let state: WaitingAttributes.ContentState
  var font: Font
  var body: some View {
    Text(timerInterval: state.startedAt...state.deadline, countsDown: true)
      .font(font.weight(.semibold).monospacedDigit())
      .foregroundStyle(amber)
      .multilineTextAlignment(.trailing)
      .frame(maxWidth: 54)
  }
}

/// The window draining away: the one genuinely urgent fact here, since a
/// request not answered inside it cannot be revived afterwards.
private struct Meter: View {
  let state: WaitingAttributes.ContentState
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      ProgressView(timerInterval: state.startedAt...state.deadline, countsDown: true) {
        EmptyView()
      } currentValueLabel: {
        EmptyView()
      }
      .progressViewStyle(.linear)
      .tint(amber)
      .scaleEffect(x: 1, y: 0.7, anchor: .center)
      .clipShape(Capsule())

      HStack(spacing: 5) {
        Text(timerInterval: state.startedAt...state.deadline, countsDown: true)
          .font(.caption2.weight(.bold).monospacedDigit())
          .foregroundStyle(amber)
          .frame(maxWidth: 46, alignment: .leading)
        Text("LEFT TO ANSWER")
          .font(.system(size: 10, weight: .semibold))
          .kerning(0.6)
          .foregroundStyle(.white.opacity(0.45))
          .lineLimit(1)
        if state.more > 0 {
          Spacer(minLength: 4)
          Text(state.more == 1 ? "1 more waiting" : "\(state.more) more waiting")
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.4))
            .lineLimit(1)
        }
      }
    }
  }
}

/// Allow and Not now, drawn on the card itself. Before iOS 17 a Live Activity
/// cannot carry a button at all, so it says where to go rather than showing
/// something that would do nothing.
private struct Answers: View {
  let state: WaitingAttributes.ContentState
  var body: some View {
    if #available(iOS 17.0, *) {
      HStack(spacing: 9) {
        Button(intent: AnswerRequestIntent(requestId: state.requestId, answer: "decline")) {
          Text("Not now")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.9))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(.white.opacity(0.13), in: Capsule())
        }
        .buttonStyle(.plain)

        Button(intent: AnswerRequestIntent(requestId: state.requestId, answer: "allow")) {
          Text("Allow")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(deepNavy)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(amber, in: Capsule())
        }
        .buttonStyle(.plain)
      }
    } else {
      Text("Open Assentry to answer")
        .font(.footnote.weight(.medium))
        .foregroundStyle(.white.opacity(0.6))
    }
  }
}

private struct LockScreenCard: View {
  let state: WaitingAttributes.ContentState

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 9) {
        Wordmark(height: 13)
        Text(state.agent)
          .font(.footnote.weight(.medium))
          .foregroundStyle(.white.opacity(0.7))
          .lineLimit(1)
          .layoutPriority(1)
        Spacer(minLength: 6)
        DomainChip(domain: state.domain)
      }
      Headline(state: state)
      Meter(state: state)
      Answers(state: state)
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      // A little depth, warm where the deadline is: flat navy read as a
      // system sheet rather than as something of ours.
      LinearGradient(
        colors: [navy, deepNavy],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
      )
      .overlay(alignment: .topTrailing) {
        Circle()
          .fill(amber.opacity(0.13))
          .frame(width: 140, height: 140)
          .blur(radius: 50)
          .offset(x: 40, y: -50)
      }
    )
    // Only the card's own chrome opens the app. A tap must not land on a
    // button by accident, and the buttons are the point of the card.
    .widgetURL(URL(string: "assentry://\(state.opens)"))
  }
}
