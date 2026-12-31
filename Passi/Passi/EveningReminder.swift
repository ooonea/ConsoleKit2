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
    /// The following days are always included, with no step count, so the reminder does not depend on the app opening again.
    static func plan(now: Date, steps: Int, goal: Int, calendar: Calendar = .current, days: Int = horizonDays) -> [Planned] {
        var planned: [Planned] = []
        let start = calendar.startOfDay(for: now)
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start),
                  let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) else { continue }
            if offset == 0 {
                guard now < fire, shouldSend(steps: steps, goal: goal) else { continue }
                planned.append(Planned(id: identifier(for: day, calendar: calendar), fire: fire, remaining: remaining(steps: steps, goal: goal)))
            } else {
                planned.append(Planned(id: identifier(for: day, calendar: calendar), fire: fire, remaining: nil))
            }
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

    /// A failed read is not zero steps. Nil means the existing reminder must stay as it is.
    static func refreshedSteps(motion: Int?, health: Int?, previous: Int?) -> Int? {
        let readings = [motion, health, previous].compactMap { $0 }
        return readings.max()
    }

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func sync(steps: Int, goal: Int, generation: Int, now: Date = Date(), calendar: Calendar = .current, defaults: UserDefaults = .standard) async {
        await ReminderGate.shared.run(generation: generation) {
            await writeSchedule(steps: steps, goal: goal, generation: generation, now: now, calendar: calendar, defaults: defaults)
        }
    }

    /// Updates or cancels only today's reminder. Later days stay scheduled.
    /// The pending request is not removed until the decision says it should go.
    static func syncToday(steps: Int, goal: Int, generation: Int, now: Date = Date(), calendar: Calendar = .current, defaults: UserDefaults = .standard) async {
        await ReminderGate.shared.run(generation: generation) {
            await writeToday(steps: steps, goal: goal, generation: generation, now: now, calendar: calendar, defaults: defaults)
        }
    }

    static func registerBackgroundRefresh() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshID, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let work = Task {
                await refreshFromSensors()
                refresh.setTaskCompleted(success: !Task.isCancelled)
            }
            refresh.expirationHandler = {
                work.cancel()
                refresh.setTaskCompleted(success: false)
            }
        }
    }

    static func refreshFromSensors() async {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        let motion = await PedometerQuery.steps(from: start, to: Date())
        let health = await HealthSteps().dailyTotals(.stepCount, unit: .count(), days: 1, calendar: calendar)?.last?.steps
        let previous = storedSteps(on: start, calendar: calendar)
        guard let steps = refreshedSteps(motion: motion, health: health, previous: previous) else { return }
        let generation = await ReminderGate.shared.nextGeneration()
        await sync(steps: steps, goal: GoalStore.load(), generation: generation, calendar: calendar)
    }

    static func storedSteps(on day: Date, calendar: Calendar = .current, defaults: UserDefaults = .standard) -> Int? {
        guard defaults.string(forKey: lastStepsDayKey) == GoalStore.dayStamp(for: day, calendar: calendar) else { return nil }
        return defaults.object(forKey: lastStepsKey) as? Int
    }

    private static func writeSchedule(steps: Int, goal: Int, generation: Int, now: Date, calendar: Calendar, defaults: UserDefaults) async {
        guard await ReminderGate.shared.isCurrent(generation) else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        guard await ReminderGate.shared.isCurrent(generation) else { return }

        remember(steps: steps, on: now, calendar: calendar, defaults: defaults)
        let planned = plan(now: now, steps: steps, goal: goal, calendar: calendar)
        let wanted = Set(planned.map(\.id))
        let pending = await center.pendingNotificationRequests()
        let stale = pending.map(\.identifier).filter { id in
            (id.hasPrefix(notificationPrefix) || id == "stride.evening") && !wanted.contains(id)
        }
        // Remove only requests that the new plan does not include. Today's request is replaced by adding the same identifier.
        if !stale.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: stale)
        }

        for item in planned {
            guard await ReminderGate.shared.isCurrent(generation) else { return }
            let content = UNMutableNotificationContent()
            content.title = "Stride"
            content.sound = .default
            if let left = item.remaining {
                content.body = Copy.reminderBody(Formatting.steps(left))
            } else {
                content.body = Copy.reminderSoon
            }
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
        if let next = planned.first?.fire {
            scheduleRefresh(before: next)
        }
    }

    private static func writeToday(steps: Int, goal: Int, generation: Int, now: Date, calendar: Calendar, defaults: UserDefaults) async {
        guard await ReminderGate.shared.isCurrent(generation) else { return }
        let change = todayChange(now: now, steps: steps, goal: goal, calendar: calendar)
        guard change != .leave else { return }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        guard await ReminderGate.shared.isCurrent(generation) else { return }

        remember(steps: steps, on: now, calendar: calendar, defaults: defaults)
        let todayID = identifier(for: now, calendar: calendar)
        switch change {
        case .leave:
            return
        case .cancel:
            center.removePendingNotificationRequests(withIdentifiers: [todayID])
        case .replace(let left):
            guard let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) else { return }
            let content = UNMutableNotificationContent()
            content.title = "Stride"
            content.sound = .default
            content.body = Copy.reminderBody(Formatting.steps(left))
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: todayID, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    private static func remember(steps: Int, on date: Date, calendar: Calendar, defaults: UserDefaults) {
        defaults.set(steps, forKey: lastStepsKey)
        defaults.set(GoalStore.dayStamp(for: date, calendar: calendar), forKey: lastStepsDayKey)
    }

    private static func scheduleRefresh(before fire: Date) {
        let request = BGAppRefreshTaskRequest(identifier: refreshID)
        request.earliestBeginDate = fire.addingTimeInterval(-30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}

/// Serializes reminder writes and drops any update that is older than the latest request.
actor ReminderGate {
    static let shared = ReminderGate()
    private var generation = 0

    func nextGeneration() -> Int {
        generation += 1
        return generation
    }

    /// Records a generation chosen before the update task starts, so a late older task cannot become current.
    func observe(_ value: Int) {
        if value > generation { generation = value }
    }

    func isCurrent(_ value: Int) -> Bool {
        value == generation
    }

    func run(generation value: Int, _ work: () async -> Void) async {
        observe(value)
        guard value == generation else { return }
        await work()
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
