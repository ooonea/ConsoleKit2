import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: StepStore
    @EnvironmentObject private var accent: AccentStore
    @EnvironmentObject private var appearance: AppearanceStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showGoal = false
    @State private var showAchievements = false
    @State private var showHistory = false
    @State private var selectedDay: DaySteps?

    private var progress: Double {
        Formatting.progress(steps: store.steps, goal: store.goal)
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            GeometryReader { proxy in
                ScrollView {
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
                        historyButton
                            .padding(.top, 12)
                        achievementsButton
                            .padding(.top, 18)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 18)
                    // Fill the screen when it fits; scroll on small phones or with large text.
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .sheet(isPresented: $showGoal) {
            GoalSheet(goal: store.goal) { newGoal in
                store.updateGoal(newGoal)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .preferredColorScheme(appearance.colorScheme)
        }
        .sheet(isPresented: $showAchievements) {
            AchievementsView()
                .preferredColorScheme(appearance.colorScheme)
        }
        .sheet(isPresented: $showHistory) {
            HistoryView()
                .preferredColorScheme(appearance.colorScheme)
        }
        .sheet(item: $selectedDay) { day in
            DayView(day: day)
                .preferredColorScheme(appearance.colorScheme)
        }
        // One haptic per update: reaching the goal often unlocks an achievement in the same refresh.
        .sensoryFeedback(.success, trigger: store.celebrationCount + store.achievementUnlockCount)
    }

    private var achievementsButton: some View {
        Button {
            showAchievements = true
        } label: {
            HStack {
                Text(Copy.achievements)
                    .font(.system(.body, design: .rounded).weight(.medium))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(Copy.unlockedCount(unlockedAchievements, AchievementID.allCases.count))
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.muted)
                Image(systemName: "chevron.right")
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var historyButton: some View {
        Button {
            showHistory = true
        } label: {
            HStack {
                Text(Copy.history)
                    .font(.system(.body, design: .rounded).weight(.medium))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text(Copy.historyLast30)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.muted)
                Image(systemName: "chevron.right")
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var unlockedAchievements: Int {
        AchievementID.allCases.filter(store.achievements.isUnlocked).count
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                StrideWordmark()
                Text(Formatting.dayTitle(for: Date()))
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 12)
            AppearancePicker()
        }
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(Theme.track, lineWidth: Theme.ringWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(accent.color, style: StrokeStyle(lineWidth: Theme.ringWidth, lineCap: .round))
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
                    .foregroundStyle(store.steps >= store.goal ? accent.color : Theme.muted)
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
        return Copy.remaining(Formatting.steps(missing))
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
                    Button {
                        selectedDay = day
                    } label: {
                        VStack(spacing: 8) {
                            Capsule()
                                .fill(Calendar.current.isDateInToday(day.date) ? accent.color : Theme.ink.opacity(0.28))
                                .frame(height: barHeight(steps: day.steps, peak: peak))
                            Text(Formatting.weekdayLetter(for: day.date))
                                .font(.system(.caption2, design: .rounded).weight(.semibold))
                                .foregroundStyle(Calendar.current.isDateInToday(day.date) ? Theme.ink : Theme.muted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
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
