import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: StepStore
    @EnvironmentObject private var accent: AccentStore
    @Environment(\.dismiss) private var dismiss

    private var total: Int { store.history.map(\.steps).reduce(0, +) }
    private var activeDays: Int { store.history.filter { $0.steps > 0 }.count }
    private var average: Int { activeDays > 0 ? total / activeDays : 0 }
    private var best: DaySteps? { store.history.max { $0.steps < $1.steps } }
    private var goalDays: Int { store.history.filter { $0.steps >= store.goal }.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    chart
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        stat(Copy.historyTotal, Formatting.steps(total))
                        stat(Copy.historyAverage, Formatting.steps(average))
                        stat(Copy.historyBest, best.map { Formatting.steps($0.steps) } ?? "—")
                        stat(Copy.historyGoalDays, "\(goalDays)")
                    }
                    if !store.usesHealth {
                        Text(Copy.historyMotionOnly)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(24)
            }
            .background(Theme.paper)
            .navigationTitle(Copy.history)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.done) { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private var chart: some View {
        let peak = max(store.history.map(\.steps).max() ?? 0, store.goal, 1)
        return VStack(alignment: .leading, spacing: 10) {
            Text(Copy.historyLast30)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(Theme.muted)
                .textCase(.uppercase)
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(store.history) { day in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(day.steps >= store.goal ? accent.color : Theme.ink.opacity(0.32))
                        .frame(height: max(3, 120 * CGFloat(day.steps) / CGFloat(peak)))
                        .accessibilityLabel("\(Formatting.dayTitle(for: day.date)), \(Formatting.steps(day.steps)) \(Copy.steps)")
                }
            }
            .frame(height: 120, alignment: .bottom)
            HStack {
                if let first = store.history.first {
                    Text(first.date.formatted(.dateTime.day().month(.abbreviated)))
                }
                Spacer()
                if let last = store.history.last {
                    Text(last.date.formatted(.dateTime.day().month(.abbreviated)))
                }
            }
            .font(.system(.caption2, design: .rounded))
            .foregroundStyle(Theme.muted)
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(Theme.muted)
                .textCase(.uppercase)
            Text(value)
                .font(.system(.title2, design: .rounded).weight(.medium))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
