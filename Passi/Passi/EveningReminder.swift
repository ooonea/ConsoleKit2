import BackgroundTasks
import CoreMotion
import Foundation
import UserNotifications

/// Local reminder at 18:00 with the steps still missing from the goal.
/// Local notifications stay on the phone, so they work with a free Apple ID. Push notifications do not.
enum EveningReminder {
    static let notificationPrefix = "stride.evening."
    static let refreshID = "app.passi.counter.refresh"
    static let hour = 18
    /// Scheduled ahead of time so later evenings still notify if Stride stays closed
    /// and Background App Refresh does not run. iOS keeps at most 64 pending notifications.
    static let horizonDays = 14
    static let lastStepsKey = "stride.reminderSteps"
    static let lastStepsDayKey = "stride.reminderStepsDay"

    struct Planned: Equatable {
        let id: String
        let fire: Date
        let remaining: Int?
    }

    enum TodayChange: Equatable {
        case leave
        case cancel
        case replace(remaining: Int)
    }

    static func remaining(steps: Int, goal: Int) -> Int {
        max(0, goal - steps)
    }

    static func shouldSend(steps: Int, goal: Int) -> Bool {
        remaining(steps: steps, goal: goal) > 0
    }

    static func identifier(for day: Date, calendar: Calendar = .current) -> String {
        notificationPrefix + GoalStore.dayStamp(for: day, calendar: calendar)
    }

    /// Today is included only before 18:00 and only while the goal is still open.
    /// Every scheduled body stays without a step count. The live count is filled in only when the notice is shown.
    static func plan(now: Date, steps: Int, goal: Int, calendar: Calendar = .current, days: Int = horizonDays) -> [Planned] {
        var planned: [Planned] = []
        let start = calendar.startOfDay(for: now)
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) else { continue }
            if offset == 0 {
                guard now < fire, shouldSend(steps: steps, goal: goal) else { continue }
            }
            planned.append(Planned(id: identifier(for: day, calendar: calendar), fire: fire, remaining: nil))
        }
        return planned
    }

    /// Decide before touching the pending request. At or after 18:00 the pending reminder is left alone.
    static func todayChange(now: Date, steps: Int, goal: Int, calendar: Calendar = .current) -> TodayChange {
        guard let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) else { return .leave }
        guard now < fire else { return .leave }
        if shouldSend(steps: steps, goal: goal) {
            return .replace(remaining: remaining(steps: steps, goal: goal))
        }
        return .cancel
    }

    /// A failed read is not zero steps. Health 0 is not a reading when the motion query failed.
    /// Nil means the existing reminder must stay as it is.
    static func refreshedSteps(motion: Int?, health: Int?, previous: Int?) -> Int? {
        let healthReading: Int?
        if let health, health > 0 {
            healthReading = health
        } else if motion != nil {
            healthReading = health
        } else {
            healthReading = nil
        }
        let readings = [motion, healthReading, previous].compactMap { $0 }
        return readings.max()
    }

    /// Scheduling waits until access is ready and today's steps have been loaded.
    static func canSchedule(accessReady: Bool, stepsKnown: Bool) -> Bool {
        accessReady && stepsKnown
    }

    /// The notification prompt waits until the intro is finished, access is ready, and today's steps are loaded.
    /// Asking earlier skips the prompt, and nothing asks again after motion access is granted.
    static func shouldAskForNotifications(introFinished: Bool, accessReady: Bool, stepsKnown: Bool) -> Bool {
        introFinished && canSchedule(accessReady: accessReady, stepsKnown: stepsKnown)
    }

    /// A schedule rewrite must not drop today's reminder after 18:00 while it is still pending and steps are missing.
    /// The plan omits today once 18:00 has passed, so the pending identifier has to be kept separately.
    static func identifiersToKeep(now: Date, steps: Int, goal: Int, pending: [String], calendar: Calendar = .current) -> Set<String> {
        var kept = Set(plan(now: now, steps: steps, goal: goal, calendar: calendar).map(\.id))
        guard let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) else { return kept }
        let todayID = identifier(for: now, calendar: calendar)
        if now >= fire, pending.contains(todayID), shouldSend(steps: steps, goal: goal) {
            kept.insert(todayID)
        }
        return kept
    }

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func nextGeneration() -> Int {
        ReminderClock.shared.next()
    }

    static func sync(steps: Int, goal: Int, generation: Int, now: Date = Date(), calendar: Calendar = .current, defaults: UserDefaults = .standard) async {
        await ReminderGate.shared.run(generation: generation) {
            await writeSchedule(steps: steps, goal: goal, generation: generation, now: now, calendar: calendar, defaults: defaults)
        }
    }

    static func registerBackgroundRefresh() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshID, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let completion = TaskCompletion(refresh)
            let work = Task {
                await refreshFromSensors()
                completion.finish(success: !Task.isCancelled)
            }
            refresh.expirationHandler = {
                work.cancel()
                completion.finish(success: false)
            }
        }
    }

    static func refreshFromSensors() async {
        let startedAt = ReminderClock.shared.current()
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        let motion = await PedometerQuery.steps(from: start, to: Date())
        let healthRaw = await HealthSteps().dailyTotals(.stepCount, unit: .count(), days: 1, calendar: calendar)?.last?.steps
        let previous = storedSteps(on: start, calendar: calendar)
        guard ReminderClock.shared.current() == startedAt else { return }
        let live = StrideNotice.liveSteps(motion: motion, health: healthRaw)
        let goal = GoalStore.load()
        let now = Date()
        let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now)
        if let fire, now >= fire {
            await StrideNotice.deliverEvening(liveSteps: live, goal: goal, now: now, calendar: calendar)
        } else if let live, !shouldSend(steps: live, goal: goal) {
            let ids = StrideNotice.eveningIdentifiers(for: now, calendar: calendar)
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
        }
        guard let steps = refreshedSteps(motion: motion, health: healthRaw, previous: previous) else {
            scheduleRefresh(around: now, planned: [], calendar: calendar)
            return
        }
        let generation = ReminderClock.shared.next()
        await sync(steps: steps, goal: goal, generation: generation, calendar: calendar)
    }

    static func prepareBackgroundRefresh(now: Date = Date(), calendar: Calendar = .current) {
        scheduleRefresh(around: now, planned: [], calendar: calendar)
    }

    /// Fresh motion or Health reading. Nil when neither sensor answered. A saved count is not a live reading.
    static func readLiveSteps(calendar: Calendar = .current) async -> Int? {
        let start = calendar.startOfDay(for: Date())
        let motion = await PedometerQuery.steps(from: start, to: Date())
        let healthRaw = await HealthSteps().dailyTotals(.stepCount, unit: .count(), days: 1, calendar: calendar)?.last?.steps
        return StrideNotice.liveSteps(motion: motion, health: healthRaw)
    }

    static func storedSteps(on day: Date, calendar: Calendar = .current, defaults: UserDefaults = .standard) -> Int? {
        guard defaults.string(forKey: lastStepsDayKey) == GoalStore.dayStamp(for: day, calendar: calendar) else { return nil }
        return defaults.object(forKey: lastStepsKey) as? Int
    }

    private static func writeSchedule(steps: Int, goal: Int, generation: Int, now: Date, calendar: Calendar, defaults: UserDefaults) async {
        guard ReminderClock.shared.isCurrent(generation) else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        guard ReminderClock.shared.isCurrent(generation) else { return }

        remember(steps: steps, on: now, calendar: calendar, defaults: defaults)
        let planned = plan(now: now, steps: steps, goal: goal, calendar: calendar)
        let pending = await center.pendingNotificationRequests()
        guard ReminderClock.shared.isCurrent(generation) else { return }
        let kept = identifiersToKeep(now: now, steps: steps, goal: goal, pending: pending.map(\.identifier), calendar: calendar)
        let stale = pending.map(\.identifier).filter { id in
            (id.hasPrefix(notificationPrefix) || id == "stride.evening") && !kept.contains(id)
        }
        if !stale.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: stale)
        }

        for item in planned {
            guard ReminderClock.shared.isCurrent(generation) else { return }
            let content = UNMutableNotificationContent()
            content.title = "Stride"
            content.sound = .default
            // Never store a remaining count. Walking after this write would make that number stale by 18:00.
            content.body = Copy.reminderSoon
            content.userInfo = [StrideNotice.kindKey: StrideNotice.Kind.evening.rawValue]
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
        if !shouldSend(steps: steps, goal: goal) {
            let ids = StrideNotice.eveningIdentifiers(for: now, calendar: calendar)
            center.removePendingNotificationRequests(withIdentifiers: ids)
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
        scheduleRefresh(around: now, planned: planned, calendar: calendar)
    }

    private static func remember(steps: Int, on date: Date, calendar: Calendar, defaults: UserDefaults) {
        defaults.set(steps, forKey: lastStepsKey)
        defaults.set(GoalStore.dayStamp(for: date, calendar: calendar), forKey: lastStepsDayKey)
    }

    private static func scheduleRefresh(around now: Date, planned: [Planned], calendar: Calendar) {
        let request = BGAppRefreshTaskRequest(identifier: refreshID)
        if let todayFire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now), now < todayFire {
            request.earliestBeginDate = todayFire
        } else if let next = planned.first?.fire {
            request.earliestBeginDate = next.addingTimeInterval(-30 * 60)
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
                  let nextFire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: tomorrow) {
            request.earliestBeginDate = nextFire
        } else {
            return
        }
        try? BGTaskScheduler.shared.submit(request)
    }
}

/// One generation sequence for the app and the background refresh.
final class ReminderClock: @unchecked Sendable {
    static let shared = ReminderClock()
    private let lock = NSLock()
    private var generation = 0

    func next() -> Int {
        lock.lock()
        defer { lock.unlock() }
        generation += 1
        return generation
    }

    func current() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return generation
    }

    func isCurrent(_ value: Int) -> Bool {
        current() == value
    }
}

/// Runs one reminder write at a time. The lock stays held across awaits, so an older write cannot finish after a newer one.
actor ReminderGate {
    static let shared = ReminderGate()
    private var busy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func run(generation: Int, _ work: () async -> Void) async {
        await acquire()
        defer { release() }
        guard ReminderClock.shared.isCurrent(generation) else { return }
        await work()
    }

    private func acquire() async {
        if busy {
            await withCheckedContinuation { waiters.append($0) }
        } else {
            busy = true
        }
    }

    private func release() {
        if waiters.isEmpty {
            busy = false
        } else {
            waiters.removeFirst().resume()
        }
    }
}

/// Completes a background task once, even if expiration and the refresh finish together.
final class TaskCompletion: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false
    private let task: BGAppRefreshTask

    init(_ task: BGAppRefreshTask) {
        self.task = task
    }

    func finish(success: Bool) {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        finished = true
        task.setTaskCompleted(success: success)
    }
}

/// Keeps the pedometer alive until the query callback runs.
private enum PedometerQuery {
    private static let pedometer = CMPedometer()

    static func steps(from start: Date, to end: Date) async -> Int? {
        guard CMPedometer.isStepCountingAvailable() else { return nil }
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, _ in
                continuation.resume(returning: data?.numberOfSteps.intValue)
            }
        }
    }
}
