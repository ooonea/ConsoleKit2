import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: StepStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showGoal = false

    private var progress: Double {
        Formatting.progress(steps: store.steps, goal: store.goal)
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Spacer(minLength: 12)
                ring
                goalButton
                    .padding(.top, 22)
                Spacer(minLength: 18)
                metrics
                weekStrip
                    .padding(.top, 22)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 18)
        }
        .sheet(isPresented: $showGoal) {
            GoalSheet(goal: store.goal) { newGoal in
                store.updateGoal(newGoal)
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sensoryFeedback(.success, trigger: store.celebrateGoal) { _, newValue in
            newValue
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Passi")
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(Theme.accent)
                .textCase(.uppercase)
            Spacer()
            Text(Formatting.dayTitle(for: Date()))
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.trailing)
        }
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(Theme.track, lineWidth: Theme.ringWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: Theme.ringWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.7), value: progress)

            VStack(spacing: 4) {
                Text(Formatting.steps(store.steps))
                    .font(.system(size: 64, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                Text(Copy.stepsToday)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 36)
        }
        .frame(width: Theme.ringSize, height: Theme.ringSize)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.stepsAccessibility(Formatting.steps(store.steps), Formatting.steps(store.goal)))
    }

    private var goalButton: some View {
        Button {
            showGoal = true
        } label: {
            VStack(spacing: 4) {
                Text(Copy.ofGoal(Formatting.steps(store.goal)))
                    .font(.system(.body, design: .rounded).weight(.medium))
                    .foregroundStyle(Theme.ink)
                Text(goalCaption)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(store.steps >= store.goal ? Theme.accent : Theme.muted)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(Copy.goalHint)
    }

    private var goalCaption: String {
        if store.steps >= store.goal {
            return Copy.goalReached
        }
        let missing = max(0, store.goal - store.steps)
        return "\(Formatting.steps(missing)) \(Copy.remaining)"
    }

    private var metrics: some View {
        HStack(spacing: 12) {
            metric(title: Copy.distance, value: Formatting.distance(meters: store.distanceMeters))
            metric(title: Copy.floors, value: Formatting.floors(store.floors))
        }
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

    private var weekStrip: some View {
        let peak = max(store.week.map(\.steps).max() ?? 0, store.goal, 1)
        return VStack(alignment: .leading, spacing: 12) {
            Text(Copy.week)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(Theme.muted)
                .textCase(.uppercase)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(store.week) { day in
                    VStack(spacing: 8) {
                        Capsule()
                            .fill(Calendar.current.isDateInToday(day.date) ? Theme.accent : Theme.ink.opacity(0.18))
                            .frame(height: barHeight(steps: day.steps, peak: peak))
                        Text(Formatting.weekdayLetter(for: day.date))
                            .font(.system(.caption2, design: .rounded).weight(.semibold))
                            .foregroundStyle(Calendar.current.isDateInToday(day.date) ? Theme.ink : Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("\(Formatting.dayTitle(for: day.date)), \(Formatting.steps(day.steps)) \(Copy.steps)")
                }
            }
            .frame(height: 92, alignment: .bottom)
        }
    }

    private func barHeight(steps: Int, peak: Int) -> CGFloat {
        let ratio = CGFloat(steps) / CGFloat(peak)
        return max(8, 64 * ratio)
    }
}
