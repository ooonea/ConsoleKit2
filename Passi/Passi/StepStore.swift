import CoreMotion
import HealthKit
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
    /// Last 30 days, oldest first. Days before the motion sensor history rely on Health.
    @Published private(set) var history: [DaySteps] = []
    @Published private(set) var usesHealth = false
    @Published private(set) var access: AccessState = .unknown
    @Published private(set) var goal: Int
    @Published private(set) var celebrationCount = 0
    @Published private(set) var achievements: AchievementRecord
    @Published private(set) var achievementUnlockCount = 0
    @Published private(set) var needsIntro: Bool

    private let pedometer = CMPedometer()
    private let health = HealthSteps()
    private var healthQuery: HKObserverQuery?
    private var loadGeneration = 0
    /// The local day the published totals belong to, as a date stamp, so a missed midnight
    /// notification cannot carry them over and a time-zone change within the same day does not clear them.
    private var totalsDay: String?
    private let defaults: UserDefaults
    private let calendar: Calendar
    private var refreshTask: Task<Void, Never>?
    private var liveUpdatesStart: Date?
    private var dayBoundaryObservers: [NSObjectProtocol] = []
    private var usingDemo = false
    private var stepsKnown = false
    private var notificationPromptInFlight = false

    private let requestedKey = "passi.didRequestAccess"
    private let healthRequestedKey = "stride.didRequestHealth"
    private let introKey = "stride.didFinishIntro"

    init(defaults: UserDefaults = .standard, calendar: Calendar = .autoupdatingCurrent) {
        self.defaults = defaults
        self.calendar = calendar
        self.goal = GoalStore.load(defaults: defaults)
        self.week = Self.emptyWeek(calendar: calendar)
        self.achievements = AchievementStore.load(defaults: defaults)
        #if DEBUG
        let demo = ProcessInfo.processInfo.arguments.contains("-PassiDemo")
        #else
        let demo = false
        #endif
        self.needsIntro = !demo && !defaults.bool(forKey: introKey)
        StrideNotice.seedAnnouncedBadges(record: achievements, defaults: defaults)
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
        Task {
            // Installs updated from Passi already answered the motion prompt but were never asked about Health.
            await requestHealthIfNeeded()
            await refreshAuthorizationAndData()
            await askForNotificationsIfNeeded()
        }
    }

    private func requestHealthIfNeeded() async {
        guard HealthSteps.isAvailable, !defaults.bool(forKey: healthRequestedKey) else { return }
        if await health.requestAccess() {
            defaults.set(true, forKey: healthRequestedKey)
        }
    }

    func requestAccess() async {
        defaults.set(true, forKey: requestedKey)
        await requestHealthIfNeeded()
        await primePedometerPermission()
        await refreshAuthorizationAndData()
        await askForNotificationsIfNeeded()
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
        WidgetSnapshotWriter.write(steps: steps, goal: goal)
        syncReminder()
        Task { await announceNotices(fresh: []) }
    }

    func finishIntro(goal newGoal: Int) async {
        updateGoal(newGoal)
        defaults.set(true, forKey: introKey)
        needsIntro = false
        await askForNotificationsIfNeeded()
    }

    /// Ask only after the intro is finished, access is ready, and today's steps are loaded.
    /// A first launch can finish the intro before motion access, so the prompt is asked again once those are ready.
    func askForNotificationsIfNeeded() async {
        guard EveningReminder.shouldAskForNotifications(introFinished: !needsIntro, accessReady: access == .ready, stepsKnown: stepsKnown), !usingDemo else { return }
        guard !notificationPromptInFlight else { return }
        notificationPromptInFlight = true
        defer { notificationPromptInFlight = false }
        if await EveningReminder.authorizationStatus() == .notDetermined {
            _ = await EveningReminder.requestAuthorization()
        }
        syncReminder()
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func refreshAuthorizationAndData() async {
        let motionAvailable = CMPedometer.isStepCountingAvailable()
        let healthReadable = await healthSteps(days: 1) != nil
        usesHealth = healthReadable && defaults.bool(forKey: healthRequestedKey)
        guard motionAvailable || healthReadable else {
            access = .unavailable
            stopLiveUpdates()
            return
        }

        if !motionAvailable {
            access = .ready
            startLiveUpdates()
            await loadTodayAndWeek()
            return
        }

        switch CMPedometer.authorizationStatus() {
        case .notDetermined:
            guard defaults.bool(forKey: requestedKey) else {
                access = .needsPermission
                return
            }
        case .denied, .restricted:
            if healthReadable {
                access = .ready
                startLiveUpdates()
                await loadTodayAndWeek()
                return
            }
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
        // Several refreshes can overlap; only the newest one may publish its results.
        loadGeneration += 1
        let generation = loadGeneration
        resetTotalsIfDayChanged(start)
        let sample = await queryPedometer(from: start, to: Date())
        async let healthToday = healthSteps(days: 1)
        async let healthDistance = health.dailyTotals(.distanceWalkingRunning, unit: .meter(), days: 1, calendar: calendar)
        async let healthFloors = health.dailyTotals(.flightsClimbed, unit: .count(), days: 1, calendar: calendar)
        let healthStepCount = await healthToday?.last?.steps
        let motionDistance = sample?.distance
        let healthDistanceToday = await healthDistance?.last.map { Double($0.steps) }
        let healthFloorsToday = await healthFloors?.last?.steps
        guard generation == loadGeneration, start == calendar.startOfDay(for: Date()) else { return }

        // Health never says whether reading was denied; it simply returns no samples.
        // Treat Health as in use only once it has actually returned data.
        if (healthStepCount ?? 0) > 0 { usesHealth = true }
        // Live updates may have moved the count forward while these queries ran.
        steps = max(steps, sample?.steps ?? 0, healthStepCount ?? 0)

        distanceMeters = [distanceMeters, motionDistance, healthDistanceToday].compactMap { $0 }.max()
        floors = [floors, sample?.floors, healthFloorsToday].compactMap { $0 }.max()

        let loadedHistory = await loadHistory(todaySteps: steps)
        guard generation == loadGeneration else { return }
        history = loadedHistory
        week = Array(history.suffix(7))
        stepsKnown = true
        WidgetSnapshotWriter.write(steps: steps, goal: goal)
        evaluateCelebration()
        let fresh = evaluateAchievements()
        await announceNotices(fresh: fresh)
        // Steps are known only now. Ask here so a prompt skipped before access is not lost.
        await askForNotificationsIfNeeded()
    }

    /// Daily steps for the last 30 days: the higher of Health and the motion sensor for each day.
    private func loadHistory(todaySteps: Int) async -> [DaySteps] {
        let today = calendar.startOfDay(for: Date())
        let healthDays = await healthSteps(days: 30) ?? []
        let healthByDay = Dictionary(uniqueKeysWithValues: healthDays.map { (calendar.startOfDay(for: $0.date), $0.steps) })
        var days: [DaySteps] = []
        for offset in (0..<30).reversed() {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let next = calendar.date(byAdding: .day, value: 1, to: day) else { continue }
            var value = healthByDay[day] ?? 0
            // The motion sensor keeps about seven days of history.
            if offset < 7 {
                value = max(value, (await queryPedometer(from: day, to: min(next, Date())))?.steps ?? 0)
            }
            if offset == 0 { value = max(value, todaySteps) }
            days.append(DaySteps(date: day, steps: value))
        }
        return days
    }

    private func healthSteps(days: Int) async -> [DaySteps]? {
        await health.dailyTotals(.stepCount, unit: .count(), days: days, calendar: calendar)
    }

    private func startLiveUpdates() {
        startPedometerUpdates()
        if healthQuery == nil {
            healthQuery = health.observeSteps { [weak self] in
                Task { @MainActor in await self?.refresh() }
            }
        }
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
        health.stop(healthQuery)
        healthQuery = nil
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
        resetTotalsIfDayChanged(start)
        steps = max(sample.steps, usesHealth ? steps : 0)
        if let distance = sample.distance, distance > (distanceMeters ?? 0) {
            distanceMeters = distance
        }
        if let floors = sample.floors, floors > (self.floors ?? 0) {
            self.floors = floors
        }
        if let index = week.indices.last, calendar.isDateInToday(week[index].date) {
            week[index] = DaySteps(date: week[index].date, steps: max(week[index].steps, steps))
        }
        if let index = history.indices.last, calendar.isDateInToday(history[index].date) {
            history[index] = DaySteps(date: history[index].date, steps: max(history[index].steps, steps))
        }
        evaluateCelebration()
        let fresh = evaluateAchievements()
        WidgetSnapshotWriter.write(steps: steps, goal: goal)
        // A live update rewrites the full schedule, so later evenings stay queued even if a previous schedule was interrupted.
        syncReminder()
        Task { await announceNotices(fresh: fresh) }
    }

    private func syncReminder() {
        guard EveningReminder.canSchedule(accessReady: access == .ready, stepsKnown: stepsKnown), !needsIntro, !usingDemo else { return }
        let steps = steps
        let goal = goal
        let generation = EveningReminder.nextGeneration()
        Task { await EveningReminder.sync(steps: steps, goal: goal, generation: generation, calendar: calendar) }
    }

    @discardableResult
    private func evaluateAchievements() -> [AchievementID] {
        var record = achievements
        let fresh = AchievementEngine.evaluate(record: &record, today: Date(), todaySteps: steps, week: week, goal: goal, calendar: calendar)
        guard record != achievements else { return [] }
        achievements = record
        if !usingDemo {
            AchievementStore.save(record, defaults: defaults)
        }
        if !fresh.isEmpty {
            achievementUnlockCount += 1
        }
        return fresh
    }

    /// Re-read the sensors, then post a goal or badge notice from that live count.
    private func announceNotices(fresh: [AchievementID]) async {
        guard !usingDemo, !needsIntro, access == .ready else { return }
        let goalStillOpen = GoalStore.shouldAnnounceGoal(steps: steps, goal: goal, defaults: defaults, calendar: calendar)
        guard goalStillOpen || !fresh.isEmpty else { return }
        let live = await EveningReminder.readLiveSteps()
        // Prefer the sensor read taken for this notice. The count just loaded in this refresh is current too; a count saved on an earlier day is not used.
        let current = live ?? (stepsKnown ? steps : nil)
        await StrideNotice.announceGoal(liveSteps: current, goal: goal, calendar: calendar, defaults: defaults)
        await StrideNotice.announceBadges(fresh, record: achievements, liveSteps: current, goal: goal, week: week, calendar: calendar, defaults: defaults)
    }

    private func primePedometerPermission() async {
        guard CMPedometer.isStepCountingAvailable() else { return }
        _ = await queryPedometer(from: calendar.startOfDay(for: Date()), to: Date())
    }

    /// Steps, distance, and floors for one day in the week strip. Today uses the values already on screen.
    func detail(for day: DaySteps) async -> DayDetail {
        let start = calendar.startOfDay(for: day.date)
        if calendar.isDateInToday(start) {
            return DayDetail(steps: steps, distanceMeters: distanceMeters, floors: floors)
        }
        #if DEBUG
        if usingDemo {
            return DayDetail(steps: day.steps, distanceMeters: nil, floors: nil)
        }
        #endif
        let end = min(calendar.date(byAdding: .day, value: 1, to: start) ?? start, Date())
        let sample = await queryPedometer(from: start, to: end)
        let offset = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: Date())).day ?? 0
        let span = max(1, offset + 1)
        let healthSteps = await health.dailyTotals(.stepCount, unit: .count(), days: span, calendar: calendar)?
            .last { calendar.isDate($0.date, inSameDayAs: start) }?.steps
        let healthDistance = await health.dailyTotals(.distanceWalkingRunning, unit: .meter(), days: span, calendar: calendar)?
            .last { calendar.isDate($0.date, inSameDayAs: start) }
            .map { Double($0.steps) }
        let healthFloors = await health.dailyTotals(.flightsClimbed, unit: .count(), days: span, calendar: calendar)?
            .last { calendar.isDate($0.date, inSameDayAs: start) }?.steps
        return DayDetail(
            steps: DayDetail.steps(strip: day.steps, motion: sample?.steps, health: healthSteps),
            distanceMeters: [sample?.distance, healthDistance].compactMap { $0 }.max(),
            floors: [sample?.floors, healthFloors].compactMap { $0 }.max()
        )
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

    private func resetTotalsIfDayChanged(_ start: Date) {
        let day = GoalStore.dayStamp(for: start, calendar: calendar)
        guard totalsDay != day else { return }
        totalsDay = day
        steps = 0
        stepsKnown = false
        distanceMeters = nil
        floors = nil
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
        let month = [9120, 11040, 3980, 7650, 12480, 6890, 4320, 9870, 10110, 5540, 8760, 13200, 7210, 6050, 9440, 10880, 4760, 8120, 11650, 3990, 7480, 10230, 8910]
            history = (month + samples).enumerated().compactMap { index, value in
                guard let day = calendar.date(byAdding: .day, value: index - 29, to: today) else { return nil }
                return DaySteps(date: day, steps: value)
            }
            week = samples.enumerated().compactMap { index, value in
            guard let day = calendar.date(byAdding: .day, value: index - 6, to: today) else { return nil }
            return DaySteps(date: day, steps: value)
        }
        evaluateAchievements()
        WidgetSnapshotWriter.write(steps: steps, goal: goal)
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
