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

    struct Planned: Equatable {
        let id: String
        let fire: Date
        let remaining: Int?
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

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func sync(steps: Int, goal: Int, now: Date = Date(), calendar: Calendar = .current) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ours = pending.map(\.identifier).filter { $0.hasPrefix(notificationPrefix) || $0 == "stride.evening" }
        center.removePendingNotificationRequests(withIdentifiers: ours)

        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let planned = plan(now: now, steps: steps, goal: goal, calendar: calendar)
        for item in planned {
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

    /// Updates or cancels only today's reminder. Later days stay scheduled.
    static func syncToday(steps: Int, goal: Int, now: Date = Date(), calendar: Calendar = .current) async {
        let center = UNUserNotificationCenter.current()
        let todayID = identifier(for: now, calendar: calendar)
        center.removePendingNotificationRequests(withIdentifiers: [todayID, "stride.evening"])

        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        guard let today = plan(now: now, steps: steps, goal: goal, calendar: calendar, days: 1).first else { return }

        let content = UNMutableNotificationContent()
        content.title = "Stride"
        content.sound = .default
        content.body = Copy.reminderBody(Formatting.steps(today.remaining ?? 0))
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: today.fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        let request = UNNotificationRequest(identifier: today.id, content: content, trigger: trigger)
        try? await center.add(request)
    }

    static func registerBackgroundRefresh() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshID, using: nil) { task in
            guard let refresh = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let work = Task {
                await refreshFromSensors()
                refresh.setTaskCompleted(success: true)
            }
            refresh.expirationHandler = { work.cancel() }
        }
    }

    static func refreshFromSensors() async {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        let motion = await pedometerSteps(from: start, to: Date())
        let health = await HealthSteps().dailyTotals(.stepCount, unit: .count(), days: 1, calendar: calendar)?.last?.steps ?? 0
        await sync(steps: max(motion, health), goal: GoalStore.load(), calendar: calendar)
    }

    private static func scheduleRefresh(before fire: Date) {
        let request = BGAppRefreshTaskRequest(identifier: refreshID)
        request.earliestBeginDate = fire.addingTimeInterval(-30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func pedometerSteps(from start: Date, to end: Date) async -> Int {
        guard CMPedometer.isStepCountingAvailable() else { return 0 }
        return await withCheckedContinuation { continuation in
            CMPedometer().queryPedometerData(from: start, to: end) { data, _ in
                continuation.resume(returning: data?.numberOfSteps.intValue ?? 0)
            }
        }
    }
}
