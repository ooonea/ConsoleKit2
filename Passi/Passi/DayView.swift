import SwiftUI
import UIKit

/// One day from the week strip. History stays a separate screen for the last 30 days.
struct DayView: View {
    @EnvironmentObject private var store: StepStore
    @EnvironmentObject private var accent: AccentStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    let day: DaySteps
    @State private var distanceMeters: Double?
    @State private var floors: Int?
    @State private var loadedSteps: Int?
    @State private var heldSteps: Int?
    @State private var heldDistance: Double?
    @State private var heldFloors: Int?
    @State private var now = Date()

    private var isToday: Bool {
        Calendar.current.isDate(day.date, inSameDayAs: now)
    }

    private var steps: Int {
        if isToday { return store.steps }
        return max(day.steps, loadedSteps ?? heldSteps ?? 0)
    }

    private var shownDistance: Double? {
        isToday ? store.distanceMeters : (distanceMeters ?? heldDistance)
    }

    private var shownFloors: Int? {
        isToday ? store.floors : (floors ?? heldFloors)
    }

    private var reloadID: String {
        let dayStamp = GoalStore.dayStamp(for: day.date)
        let nowStamp = GoalStore.dayStamp(for: now)
        return "\(dayStamp)-\(nowStamp)"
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
                            .foregroundStyle(steps >= store.goal ? accent.color : Theme.muted)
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
        .task(id: reloadID) {
            let requested = reloadID
            if isToday {
                holdLiveValues()
                return
            }
            let detail = await store.detail(for: day)
            guard DayDetail.shouldApply(started: requested, current: reloadID, cancelled: Task.isCancelled) else { return }
            loadedSteps = detail.steps
            distanceMeters = detail.distanceMeters
            floors = detail.floors
        }
        .onChange(of: store.steps) { _, _ in
            if isToday { holdLiveValues() }
        }
        .onChange(of: store.distanceMeters) { _, _ in
            if isToday { holdLiveValues() }
        }
        .onChange(of: store.floors) { _, _ in
            if isToday { holdLiveValues() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = Date() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            now = Date()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = Date()
        }
    }

    private func holdLiveValues() {
        // Midnight clears today's totals. Keep the finished day's last values until its detail loads.
        if store.steps >= (heldSteps ?? 0) {
            heldSteps = store.steps
        }
        if let distance = store.distanceMeters, distance >= (heldDistance ?? 0) {
            heldDistance = distance
        }
        if let floors = store.floors, floors >= (heldFloors ?? 0) {
            heldFloors = floors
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
