import Foundation
import UserNotifications

/// Local notices for the evening reminder, the daily goal, and a new badge.
/// A notice is shown only after a live step read. A count saved earlier is never reused as the number on screen.
enum StrideNotice {
    static let eveningLivePrefix = "stride.evening.now."
    static let goalPrefix = "stride.goal."
    static let badgePrefix = "stride.badge."
    static let announcedBadgesKey = "stride.announcedBadges"
    static let eveningLiveDayKey = "stride.eveningLiveDay"
    static let kindKey = "stride.kind"
    static let badgeKey = "stride.badge"

    enum Kind: String {
        case evening
        case goal
        case badge
    }

    enum EveningShow: Equatable {
        case hide
        case withoutCount
        case remaining(Int)
    }

    /// Live steps only. A missing sensor read does not fall back to a count saved earlier.
    static func liveSteps(motion: Int?, health: Int?) -> Int? {
        EveningReminder.refreshedSteps(motion: motion, health: health, previous: nil)
    }

    /// The number on an evening notice comes from this live reading, never from the scheduled request.
    static func eveningShow(liveSteps: Int?, goal: Int) -> EveningShow {
        guard let liveSteps else { return .withoutCount }
        let left = EveningReminder.remaining(steps: liveSteps, goal: goal)
        return left > 0 ? .remaining(left) : .hide
    }

    /// A scheduled body may ask the user to open Stride. It must not keep an older remaining count.
    static func scheduledEveningBody(_ body: String, savedCountBody: String) -> Bool {
        body != savedCountBody
    }

    static func shouldAnnounceGoal(liveSteps: Int?, goal: Int, alreadyAnnouncedToday: Bool) -> Bool {
        guard !alreadyAnnouncedToday, let liveSteps else { return false }
        return liveSteps >= goal && goal > 0
    }

    static func badgesToAnnounce(fresh: [AchievementID], announced: Set<String>) -> [AchievementID] {
        fresh.filter { !announced.contains($0.rawValue) }
    }

    /// Unlocks stay pending until a notice is actually posted, so a skipped first attempt can retry.
    static func badgesAwaitingNotice(record: AchievementRecord, announced: Set<String>) -> [AchievementID] {
        AchievementID.allCases.filter { record.isUnlocked($0) && !announced.contains($0.rawValue) }
    }

    static func eveningIdentifiers(for day: Date, calendar: Calendar = .current) -> [String] {
        let scheduled = EveningReminder.identifier(for: day, calendar: calendar)
        let live = eveningLiveID(for: day, calendar: calendar)
        return [scheduled, live, scheduled + ".live", live + ".live"]
    }

    static func eveningLiveID(for day: Date, calendar: Calendar = .current) -> String {
        eveningLivePrefix + GoalStore.dayStamp(for: day, calendar: calendar)
    }

    static func goalID(for day: Date, calendar: Calendar = .current) -> String {
        goalPrefix + GoalStore.dayStamp(for: day, calendar: calendar)
    }

    static func badgeID(_ id: AchievementID) -> String {
        badgePrefix + id.rawValue
    }

    static func announcedBadges(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: announcedBadgesKey) ?? [])
    }

    /// Existing unlocks stay quiet after an update. Only badges unlocked later are announced.
    static func seedAnnouncedBadges(record: AchievementRecord, defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: announcedBadgesKey) == nil else { return }
        defaults.set(Array(record.unlocked.keys), forKey: announcedBadgesKey)
    }

    static func markBadgesAnnounced(_ ids: [AchievementID], defaults: UserDefaults = .standard) {
        var announced = announcedBadges(defaults: defaults)
        for id in ids { announced.insert(id.rawValue) }
        defaults.set(Array(announced), forKey: announcedBadgesKey)
    }

    static func eveningAlreadyShownLive(now: Date = Date(), calendar: Calendar = .current, defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: eveningLiveDayKey) == GoalStore.dayStamp(for: now, calendar: calendar)
    }

    static func markEveningShownLive(now: Date = Date(), calendar: Calendar = .current, defaults: UserDefaults = .standard) {
        defaults.set(GoalStore.dayStamp(for: now, calendar: calendar), forKey: eveningLiveDayKey)
    }

    static func authorized(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional
    }

    /// What to present when a notice is about to appear. The caller reads live steps first.
    static func presentation(
        kind: Kind,
        liveSteps: Int?,
        goal: Int,
        alreadyAnnouncedGoal: Bool,
        badgeStillUnlocked: Bool
    ) -> Presentation {
        switch kind {
        case .evening:
            switch eveningShow(liveSteps: liveSteps, goal: goal) {
            case .hide:
                return .hide
            case .withoutCount:
                return .show(Copy.reminderSoon)
            case .remaining(let left):
                return .show(Copy.reminderBody(Formatting.steps(left)))
            }
        case .goal:
            if let liveSteps {
                return liveSteps >= goal && goal > 0 ? .show(Copy.goalNotice) : .hide
            }
            // A failed second read must not hide a notice that was posted from a live count.
            return .keep
        case .badge:
            return badgeStillUnlocked ? .keep : .hide
        }
    }

    enum Presentation: Equatable {
        case hide
        case keep
        case show(String)
    }

    static func deliverEvening(liveSteps: Int?, goal: Int, now: Date = Date(), calendar: Calendar = .current, defaults: UserDefaults = .standard) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard authorized(settings.authorizationStatus) else { return }

        let todayID = EveningReminder.identifier(for: now, calendar: calendar)
        let liveID = eveningLiveID(for: now, calendar: calendar)
        let eveningIDs = eveningIdentifiers(for: now, calendar: calendar)
        switch eveningShow(liveSteps: liveSteps, goal: goal) {
        case .hide:
            center.removePendingNotificationRequests(withIdentifiers: eveningIDs)
            center.removeDeliveredNotifications(withIdentifiers: eveningIDs)
        case .withoutCount:
            break
        case .remaining(let left):
            guard !eveningAlreadyShownLive(now: now, calendar: calendar, defaults: defaults) else {
                center.removePendingNotificationRequests(withIdentifiers: [todayID])
                return
            }
            let delivered = await center.deliveredNotifications()
            let alreadyAlerted = delivered.contains { eveningIDs.contains($0.request.identifier) }
            let content = noticeContent(body: Copy.reminderBody(Formatting.steps(left)), kind: .evening)
            // A second banner would repeat the 18:00 alert. If the scheduled notice already sounded, replace it quietly.
            if alreadyAlerted {
                content.sound = nil
            }
            center.removePendingNotificationRequests(withIdentifiers: [todayID])
            let request = UNNotificationRequest(identifier: liveID, content: content, trigger: nil)
            try? await center.add(request)
            center.removeDeliveredNotifications(withIdentifiers: [todayID, todayID + ".live"])
            markEveningShownLive(now: now, calendar: calendar, defaults: defaults)
        }
    }

    static func announceGoal(liveSteps: Int?, goal: Int, now: Date = Date(), calendar: Calendar = .current, defaults: UserDefaults = .standard) async {
        let already = defaults.string(forKey: GoalStore.goalNoticeDayKey) == GoalStore.dayStamp(for: now, calendar: calendar)
        guard shouldAnnounceGoal(liveSteps: liveSteps, goal: goal, alreadyAnnouncedToday: already) else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard authorized(settings.authorizationStatus) else { return }
        let content = noticeContent(body: Copy.goalNotice, kind: .goal)
        let request = UNNotificationRequest(identifier: goalID(for: now, calendar: calendar), content: content, trigger: nil)
        do {
            try await center.add(request)
        } catch {
            return
        }
        GoalStore.markGoalAnnounced(now: now, defaults: defaults, calendar: calendar)
        await deliverEvening(liveSteps: liveSteps, goal: goal, now: now, calendar: calendar, defaults: defaults)
    }

    static func announceBadges(_ pendingUnlocks: [AchievementID], record: AchievementRecord, liveSteps: Int?, goal: Int, week: [DaySteps], now: Date = Date(), calendar: Calendar = .current, defaults: UserDefaults = .standard) async {
        let pending = badgesToAnnounce(fresh: pendingUnlocks, announced: announcedBadges(defaults: defaults))
        guard !pending.isEmpty else { return }
        guard let liveSteps else { return }

        var checked = record
        _ = AchievementEngine.evaluate(record: &checked, today: now, todaySteps: liveSteps, week: week, goal: goal, calendar: calendar)
        let confirmed = pending.filter { checked.isUnlocked($0) }
        guard !confirmed.isEmpty else { return }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard authorized(settings.authorizationStatus) else { return }

        var posted: [AchievementID] = []
        for id in confirmed {
            let content = noticeContent(body: Copy.badgeNotice(Copy.achievementTitle(id)), kind: .badge, badge: id)
            let request = UNNotificationRequest(identifier: badgeID(id), content: content, trigger: nil)
            do {
                try await center.add(request)
                posted.append(id)
            } catch {
                continue
            }
        }
        markBadgesAnnounced(posted, defaults: defaults)
    }

    static func noticeContent(body: String, kind: Kind, badge: AchievementID? = nil) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Stride"
        content.body = body
        content.sound = .default
        var info: [AnyHashable: Any] = [kindKey: kind.rawValue]
        if let badge { info[badgeKey] = badge.rawValue }
        content.userInfo = info
        return content
    }

    #if DEBUG
    /// Posts the three notice texts so a simulator screenshot can show them. Not used in the SideInstaller build.
    static func previewForScreenshots() async {
        let granted = await EveningReminder.requestAuthorization()
        guard granted else { return }
        let center = UNUserNotificationCenter.current()
        let samples: [(String, String, Kind)] = [
            ("stride.preview.evening", Copy.reminderBody(Formatting.steps(1_068)), .evening),
            ("stride.preview.goal", Copy.goalNotice, .goal),
            ("stride.preview.badge", Copy.badgeNotice(Copy.achievementTitle(.firstSteps)), .badge),
        ]
        for (index, sample) in samples.enumerated() {
            let content = noticeContent(body: sample.1, kind: sample.2, badge: sample.2 == .badge ? .firstSteps : nil)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(2 + index * 3), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: sample.0, content: content, trigger: trigger))
        }
    }
    #endif

    static func kind(of notification: UNNotification) -> Kind? {
        if let raw = notification.request.content.userInfo[kindKey] as? String, let kind = Kind(rawValue: raw) {
            return kind
        }
        let id = notification.request.identifier
        if id.hasPrefix(EveningReminder.notificationPrefix) || id.hasPrefix(eveningLivePrefix) || id == "stride.evening" {
            return .evening
        }
        if id.hasPrefix(goalPrefix) { return .goal }
        if id.hasPrefix(badgePrefix) { return .badge }
        return nil
    }
}
