import CoreMotion
import Foundation
import UIKit

enum AccessState: Equatable {
    case unknown
    case needsPermission
    case denied
    case unavailable
    case ready
}

@MainActor
final class StepStore: ObservableObject {
    @Published private(set) var steps = 0
    @Published private(set) var distanceMeters: Double?
    @Published private(set) var floors: Int?
    @Published private(set) var week: [DaySteps] = []
    @Published private(set) var access: AccessState = .unknown
    @Published private(set) var goal: Int
    @Published private(set) var celebrationCount = 0
    @Published private(set) var achievements: AchievementRecord
    @Published private(set) var achievementUnlockCount = 0

    private let pedometer = CMPedometer()
    private let defaults: UserDefaults
    private let calendar: Calendar
    private var refreshTask: Task<Void, Never>?
    private var liveUpdatesStart: Date?
    private var dayBoundaryObservers: [NSObjectProtocol] = []
    private var usingDemo = false

    private let requestedKey = "passi.didRequestAccess"

    init(defaults: UserDefaults = .standard, calendar: Calendar = .autoupdatingCurrent) {
        self.defaults = defaults
        self.calendar = calendar
        self.goal = GoalStore.load(defaults: defaults)
        self.week = Self.emptyWeek(calendar: calendar)
        self.achievements = AchievementStore.load(defaults: defaults)
    }

    func start() {
        observeDayBoundaries()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-PassiDemo") {
            applyDemo()
            return
        }
        #endif

        if !defaults.bool(forKey: requestedKey) {
            access = .needsPermission
            return
        }
        Task { await refreshAuthorizationAndData() }
    }

    func requestAccess() async {
        defaults.set(true, forKey: requestedKey)
        await primePedometerPermission()
        await refreshAuthorizationAndData()
    }

    func refresh() async {
        #if DEBUG
        if usingDemo { return }
        #endif
        guard access == .ready else { return }
        await loadTodayAndWeek()
    }

    func updateGoal(_ newGoal: Int) {
        goal = Formatting.clampGoal(newGoal)
        GoalStore.save(goal, defaults: defaults)
        evaluateCelebration()
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func refreshAuthorizationAndData() async {
        guard CMPedometer.isStepCountingAvailable() else {
            access = .unavailable
            stopLiveUpdates()
            return
        }

        switch CMPedometer.authorizationStatus() {
        case .notDetermined:
            access = .needsPermission
            return
        case .denied, .restricted:
            access = .denied
            stopLiveUpdates()
            return
        case .authorized:
            break
        @unknown default:
            access = .needsPermission
            return
        }

        access = .ready
        startLiveUpdates()
        await loadTodayAndWeek()
    }

    private func loadTodayAndWeek() async {
        let start = calendar.startOfDay(for: Date())
        // Midnight can move while the app is suspended, without a notification reaching it.
        if liveUpdatesStart != start {
            startPedometerUpdates()
        }
        let sample = await queryPedometer(from: start, to: Date())
        steps = sample?.steps ?? 0
        distanceMeters = sample?.distance
        floors = sample?.floors
        week = await loadWeek()
        evaluateCelebration()
        evaluateAchievements()
    }

    private func loadWeek() async -> [DaySteps] {
        let today = calendar.startOfDay(for: Date())
        var days: [DaySteps] = []
        for offset in (0..<7).reversed() {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let next = calendar.date(byAdding: .day, value: 1, to: day) else { continue }
            let end = min(next, Date())
            let motionValue = (await queryPedometer(from: day, to: end))?.steps ?? 0
            days.append(DaySteps(date: day, steps: motionValue))
        }
        if let last = days.indices.last, calendar.isDateInToday(days[last].date) {
            days[last] = DaySteps(date: days[last].date, steps: max(days[last].steps, steps))
        }
        return days
    }

    private func startLiveUpdates() {
        startPedometerUpdates()
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(45))
                guard !Task.isCancelled else { return }
                await self?.loadTodayAndWeek()
            }
        }
    }

    private func stopLiveUpdates() {
        pedometer.stopUpdates()
        liveUpdatesStart = nil
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func startPedometerUpdates() {
        guard CMPedometer.isStepCountingAvailable() else { return }
        pedometer.stopUpdates()
        let start = calendar.startOfDay(for: Date())
        liveUpdatesStart = start
        pedometer.startUpdates(from: start) { [weak self] data, _ in
            guard let data else { return }
            let sample = PedometerSample(data)
            Task { @MainActor in
                self?.applyLivePedometer(sample, since: start)
            }
        }
    }

    private func applyLivePedometer(_ sample: PedometerSample, since start: Date) {
        guard access == .ready, start == calendar.startOfDay(for: Date()) else { return }
        steps = sample.steps
        if let distance = sample.distance {
            distanceMeters = distance
        }
        if let floors = sample.floors {
            self.floors = floors
        }
        if let index = week.indices.last, calendar.isDateInToday(week[index].date) {
            week[index] = DaySteps(date: week[index].date, steps: sample.steps)
        }
        evaluateCelebration()
        evaluateAchievements()
    }

    private func evaluateAchievements() {
        var record = achievements
        let fresh = AchievementEngine.evaluate(record: &record, today: Date(), todaySteps: steps, week: week, goal: goal, calendar: calendar)
        guard record != achievements else { return }
        achievements = record
        if !usingDemo {
            AchievementStore.save(record, defaults: defaults)
        }
        if !fresh.isEmpty {
            achievementUnlockCount += 1
        }
    }

    private func primePedometerPermission() async {
        guard CMPedometer.isStepCountingAvailable() else { return }
        _ = await queryPedometer(from: calendar.startOfDay(for: Date()), to: Date())
    }

    private func queryPedometer(from start: Date, to end: Date) async -> PedometerSample? {
        guard CMPedometer.isStepCountingAvailable() else { return nil }
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, _ in
                if let data {
                    continuation.resume(returning: PedometerSample(data))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func evaluateCelebration() {
        if GoalStore.shouldCelebrate(steps: steps, goal: goal, defaults: defaults, calendar: calendar) {
            GoalStore.markCelebrated(defaults: defaults, calendar: calendar)
            celebrationCount += 1
        }
    }

    /// Midnight moves when the day changes and when the time zone changes.
    private func observeDayBoundaries() {
        guard dayBoundaryObservers.isEmpty else { return }
        let names: [Notification.Name] = [.NSCalendarDayChanged, .NSSystemTimeZoneDidChange]
        dayBoundaryObservers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    await self?.restartDay()
                }
            }
        }
    }

    private func restartDay() async {
        guard access == .ready, !usingDemo else { return }
        steps = 0
        distanceMeters = nil
        floors = nil
        await loadTodayAndWeek()
    }

    private static func emptyWeek(calendar: Calendar) -> [DaySteps] {
        let today = calendar.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return DaySteps(date: day, steps: 0)
        }
    }

    #if DEBUG
    private func applyDemo() {
        usingDemo = true
        achievements = AchievementRecord()
        access = .ready
        steps = 8_432
        distanceMeters = 6_180
        floors = 14
        goal = GoalStore.load(defaults: defaults)
        let today = calendar.startOfDay(for: Date())
        let samples = [6_240, 9_180, 4_760, 11_020, 7_540, 10_460, 8_432]
        week = samples.enumerated().compactMap { index, value in
            guard let day = calendar.date(byAdding: .day, value: index - 6, to: today) else { return nil }
            return DaySteps(date: day, steps: value)
        }
        evaluateAchievements()
    }
    #endif
}

private struct PedometerSample: Sendable {
    let steps: Int
    let distance: Double?
    let floors: Int?

    init(_ data: CMPedometerData) {
        steps = data.numberOfSteps.intValue
        distance = data.distance?.doubleValue
        floors = data.floorsAscended?.intValue
    }
}
