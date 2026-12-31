import BackgroundTasks
import CoreMotion
import Foundation
import UserNotifications

/// Local reminder at 18:00 with the steps still missing from the goal.
/// Local notifications stay on the phone, so they work with a free Apple ID. Push notifications do not.
enum EveningReminder {
    static let notificationID = "stride.evening"
    static let refreshID = "app.passi.counter.refresh"
    static let hour = 18

    static func remaining(steps: Int, goal: Int) -> Int {
        max(0, goal - steps)
    }

    static func shouldSend(steps: Int, goal: Int) -> Bool {
        remaining(steps: steps, goal: goal) > 0
    }

    /// The next 18:00. If that moment has passed, or today's goal is already done, the reminder moves to tomorrow.
    static func nextFire(after now: Date, steps: Int, goal: Int, calendar: Calendar = .current) -> Date? {
        guard let todayFire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) else { return nil }
        if now < todayFire, shouldSend(steps: steps, goal: goal) {
            return todayFire
        }
        return calendar.date(byAdding: .day, value: 1, to: todayFire)
    }

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func sync(steps: Int, goal: Int, now: Date = Date(), calendar: Calendar = .current) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
        guard let fire = nextFire(after: now, steps: steps, goal: goal, calendar: calendar) else { return }

        let content = UNMutableNotificationContent()
        content.title = "Stride"
        content.sound = .default
        let sameDay = calendar.isDate(fire, inSameDayAs: now)
        if sameDay {
            content.body = Copy.reminderBody(Formatting.steps(remaining(steps: steps, goal: goal)))
        } else {
            // Tomorrow's steps are not known yet. A refresh before 18:00 replaces this with the count.
            content.body = Copy.reminderSoon
        }

        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        let request = UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger)
        try? await center.add(request)
        scheduleRefresh(before: fire)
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
