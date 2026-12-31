import SwiftUI

/// One day from the week strip. History stays a separate screen for the last 30 days.
struct DayView: View {
    @EnvironmentObject private var store: StepStore
    @Environment(\.dismiss) private var dismiss
    let day: DaySteps
    @State private var distanceMeters: Double?
    @State private var floors: Int?
    @State private var loadedSteps: Int?

    private var isToday: Bool {
        Calendar.current.isDateInToday(day.date)
    }

    private var steps: Int {
        if isToday { return store.steps }
        return max(day.steps, loadedSteps ?? 0)
    }

    private var shownDistance: Double? {
        isToday ? store.distanceMeters : distanceMeters
    }

    private var shownFloors: Int? {
        isToday ? store.floors : floors
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Formatting.steps(steps))
                            .font(.system(size: 64, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                        Text(isToday ? Copy.stepsToday : Copy.steps)
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(Theme.muted)
                        Text(Copy.ofGoal(Formatting.steps(store.goal)))
                            .font(.system(.body, design: .rounded).weight(.medium))
                            .foregroundStyle(Theme.ink)
                            .padding(.top, 8)
                        Text(goalCaption)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(steps >= store.goal ? Theme.accent : Theme.muted)
                    }
                    HStack(spacing: 12) {
                        metric(title: Copy.distance, value: Formatting.distance(meters: shownDistance))
                        metric(title: Copy.floors, value: Formatting.floors(shownFloors))
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.paper)
            .navigationTitle(Formatting.dayTitle(for: day.date))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.done) { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .task(id: day.date) {
            guard !isToday else { return }
            let detail = await store.detail(for: day)
            loadedSteps = detail.steps
            distanceMeters = detail.distanceMeters
            floors = detail.floors
        }
    }

    private var goalCaption: String {
        if steps >= store.goal { return Copy.goalReached }
        return Copy.remaining(Formatting.steps(max(0, store.goal - steps)))
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .tracking(0.6)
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
