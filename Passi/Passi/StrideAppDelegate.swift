import UIKit
import UserNotifications

/// Reads live steps before a notice is shown, and replaces or hides a notice that would otherwise keep an old count.
final class StrideAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        if notification.request.identifier.hasPrefix("stride.preview.") {
            return [.banner, .sound, .list]
        }
        guard let kind = StrideNotice.kind(of: notification) else {
            return [.banner, .sound, .list]
        }
        let live = await EveningReminder.readLiveSteps()
        let goal = GoalStore.load()
        let calendar = Calendar.current
        let now = Date()
        let announcedGoal = UserDefaults.standard.string(forKey: GoalStore.goalNoticeDayKey) == GoalStore.dayStamp(for: now, calendar: calendar)
        var badgeStillUnlocked = true
        if kind == .badge {
            let raw = notification.request.content.userInfo[StrideNotice.badgeKey] as? String
                ?? notification.request.identifier.replacingOccurrences(of: StrideNotice.badgePrefix, with: "")
            if let id = AchievementID(rawValue: raw) {
                badgeStillUnlocked = await badgeHolds(id, liveSteps: live, goal: goal, calendar: calendar)
            }
        }
        switch StrideNotice.presentation(kind: kind, liveSteps: live, goal: goal, alreadyAnnouncedGoal: announcedGoal, badgeStillUnlocked: badgeStillUnlocked) {
        case .hide:
            if kind == .goal {
                GoalStore.clearGoalAnnounced(now: now, calendar: calendar)
            }
            let ids = kind == .evening ? StrideNotice.eveningIdentifiers(for: now, calendar: calendar) : [notification.request.identifier]
            center.removeDeliveredNotifications(withIdentifiers: ids)
            center.removePendingNotificationRequests(withIdentifiers: ids)
            return []
        case .keep:
            return [.banner, .sound, .list]
        case .show(let body):
            if notification.request.content.body == body {
                if kind == .evening, live != nil {
                    StrideNotice.markEveningShownLive(now: now, calendar: calendar)
                }
                return [.banner, .sound, .list]
            }
            let content = StrideNotice.noticeContent(body: body, kind: kind)
            let identifier = kind == .evening ? StrideNotice.eveningLiveID(for: now, calendar: calendar) : notification.request.identifier + ".live"
            try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil))
            if kind == .evening, live != nil {
                StrideNotice.markEveningShownLive(now: now, calendar: calendar)
                center.removePendingNotificationRequests(withIdentifiers: [EveningReminder.identifier(for: now, calendar: calendar)])
            }
            return []
        }
    }

    private func badgeHolds(_ id: AchievementID, liveSteps: Int?, goal: Int, calendar: Calendar) async -> Bool {
        let record = AchievementStore.load()
        if record.isUnlocked(id) { return true }
        guard let liveSteps else { return false }
        var checked = record
        _ = AchievementEngine.evaluate(record: &checked, today: Date(), todaySteps: liveSteps, week: [], goal: goal, calendar: calendar)
        return checked.isUnlocked(id)
    }
}
