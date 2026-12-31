import SwiftUI
import WidgetKit

struct StepsEntry: TimelineEntry {
    let date: Date
    let steps: Int
    let goal: Int
    let accent: Color

    var progress: Double {
        guard goal > 0 else { return 0 }
        return min(1, Double(steps) / Double(goal))
    }
}

struct StepsProvider: TimelineProvider {
    func placeholder(in context: Context) -> StepsEntry {
        StepsEntry(date: Date(), steps: 6_420, goal: 10_000, accent: Color("AccentColor"))
    }

    func getSnapshot(in context: Context, completion: @escaping (StepsEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StepsEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.autoupdatingCurrent
        // Refresh soon, and always right after midnight so the count starts again from zero.
        let nextMidnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(3_600)
        let refresh = min(now.addingTimeInterval(15 * 60), nextMidnight)
        completion(Timeline(entries: [entry(at: now)], policy: .after(refresh)))
    }

    private func entry(at date: Date) -> StepsEntry {
        let defaults = UserDefaults(suiteName: WidgetSnapshot.appGroup)
        let snapshot = WidgetSnapshot.load(from: defaults)
        return StepsEntry(
            date: date,
            steps: snapshot?.steps(at: date) ?? 0,
            goal: snapshot?.goal ?? 10_000,
            accent: WidgetAccent.color(from: defaults)
        )
    }
}

struct StepsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StepsEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.progress) {
                Image(systemName: "figure.walk")
            } currentValueLabel: {
                Text(entry.steps.formatted(.number.notation(.compactName)))
            }
            .gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Text(entry.steps.formatted())
                    .font(.headline)
                ProgressView(value: entry.progress)
                Text(String(format: String(localized: "widget.goal", defaultValue: "Goal %@"), entry.goal.formatted()))
                    .font(.caption2)
            }
        case .accessoryInline:
            Text(String(format: String(localized: "widget.inline", defaultValue: "%@ steps"), entry.steps.formatted()))
        default:
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    Circle().stroke(Color("Ink").opacity(0.1), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: entry.progress)
                        .stroke(entry.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(entry.steps.formatted())
                        .font(.system(.title3, design: .rounded).weight(.semibold))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .padding(12)
                }
                Text(String(format: String(localized: "widget.goal", defaultValue: "Goal %@"), entry.goal.formatted()))
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

struct StrideStepsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StrideSteps", provider: StepsProvider()) { entry in
            StepsWidgetView(entry: entry)
                .containerBackground(Color("Paper"), for: .widget)
        }
        .configurationDisplayName(Text(String(localized: "widget.name", defaultValue: "Steps")))
        .description(Text(String(localized: "widget.description", defaultValue: "Today’s steps and your goal.")))
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct StrideWidgetBundle: WidgetBundle {
    var body: some Widget {
        StrideStepsWidget()
    }
}
