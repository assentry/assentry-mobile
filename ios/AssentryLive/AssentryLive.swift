import ActivityKit
import SwiftUI
import WidgetKit

@main
struct AssentryLiveBundle: WidgetBundle {
  var body: some Widget {
    WaitingLiveActivity()
  }
}

private let navy = Color(red: 0x15 / 255.0, green: 0x29 / 255.0, blue: 0x3D / 255.0)
private let amber = Color(red: 0xF5 / 255.0, green: 0x9E / 255.0, blue: 0x0B / 255.0)

/// The waiting card from the app's Overview, in the Dynamic Island and on the lock screen.
/// Assentry starts it only when something really is waiting; it never decides anything.
struct WaitingLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WaitingAttributes.self) { context in
      LockScreenView(state: context.state)
        .activityBackgroundTint(navy)
        .activitySystemActionForegroundColor(.white)
        .widgetURL(link(context.state))
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          // The whole wordmark here, not the mark on its own: the expanded
          // island has room for the name, and the name is what is recognised.
          // Kept short so it cannot crowd the count opposite it, and drawn
          // from its own small images, as the mark is: a widget is given very
          // little memory and a full-size picture simply does not appear.
          Image("Wordmark")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .frame(height: 16)
            .foregroundStyle(.white)
            .padding(.leading, 6)
            .padding(.top, 6)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Label("\(context.state.total)", systemImage: "hourglass")
            .font(.headline)
            .foregroundStyle(amber)
            .padding(.trailing, 6)
            .padding(.top, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 4) {
            ForEach(context.state.lines, id: \.self) { line in
              Text(line).font(.headline).foregroundStyle(.white).lineLimit(1)
            }
            Text("Tap to open Assentry").font(.caption).foregroundStyle(.white.opacity(0.6))
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 6)
          .padding(.top, 6)
        }
      } compactLeading: {
        Image(systemName: "hourglass").foregroundStyle(amber)
      } compactTrailing: {
        Text("\(context.state.total)").font(.headline).foregroundStyle(amber)
      } minimal: {
        Image(systemName: "hourglass").foregroundStyle(amber)
      }
      .widgetURL(link(context.state))
      .keylineTint(amber)
    }
  }

  private func link(_ state: WaitingAttributes.ContentState) -> URL? {
    URL(string: "assentry://\(state.opens)")
  }
}

private struct LockScreenView: View {
  let state: WaitingAttributes.ContentState

  var body: some View {
    HStack(alignment: .center, spacing: 14) {
      Image("Mark")
        .resizable()
        .renderingMode(.template)
        .scaledToFit()
        .frame(width: 34, height: 34)
        .foregroundStyle(.white)
      VStack(alignment: .leading, spacing: 3) {
        Text("Assentry").font(.caption).foregroundStyle(.white.opacity(0.65))
        ForEach(state.lines, id: \.self) { line in
          Text(line).font(.headline).foregroundStyle(.white).lineLimit(1)
        }
      }
      Spacer(minLength: 0)
      Image(systemName: "hourglass").font(.title3).foregroundStyle(amber)
    }
    .padding(16)
  }
}
