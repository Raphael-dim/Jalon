import Foundation
import UserNotifications

enum LocalReminders {
    struct Notice: Equatable {
        let id: String
        let trackerID: UUID
        let components: DateComponents
        let repeats: Bool
        let message: String
        let silent: Bool
    }

    static let trackerKey = "jalonTrackerID"
    private static let prefix = "jalon.reminder."

    static func plan(for trackers: [Tracker], at now: Date, thresholds: [Int]) -> [Notice] {
        trackers.flatMap { tracker -> [Notice] in
            guard !tracker.archived, let preference = tracker.reminder, preference.isValid else { return [] }
            let base = prefix + tracker.id.uuidString
            let silent = preference.silent ?? false
            var notices: [Notice] = []

            if preference.hasCheckIn {
                let days: [Int?] = preference.days.count == 7 ? [nil] : preference.days.sorted().map(Optional.some)
                for day in days {
                    notices.append(Notice(
                        id: base + ".checkin." + (day.map(String.init) ?? "daily"),
                        trackerID: tracker.id,
                        components: DateComponents(hour: preference.hour, minute: preference.minute, weekday: day),
                        repeats: true, message: checkInMessage(for: tracker.mode), silent: silent
                    ))
                }
            }

            if tracker.mode == .abstinence && preference.hasMilestones {
                var utc = Calendar(identifier: .gregorian)
                utc.timeZone = TimeZone(secondsFromGMT: 0)!
                let nextMilestones = thresholds.sorted().compactMap { days -> Notice? in
                    let date = tracker.lastDate.addingTimeInterval(Double(days) * 86_400)
                    guard date > now else { return nil }
                    let components = utc.dateComponents([.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second], from: date)
                    return Notice(id: base + ".milestone.\(days)", trackerID: tracker.id,
                                  components: components, repeats: false,
                                  message: String(localized: "You reached a new milestone. Take a moment to appreciate how far you’ve come."),
                                  silent: silent)
                }
                notices.append(contentsOf: nextMilestones.prefix(2))
            }
            return notices
        }
    }

    private static func checkInMessage(for mode: TrackingMode) -> String {
        switch mode {
        case .abstinence: String(localized: "Take a moment to check in on your progress.")
        case .activity: String(localized: "How is your goal going this week?")
        case .elapsed: String(localized: "Update your tracker if anything has changed.")
        }
    }

    static func authorization() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    static func requestPermission() async throws -> Bool {
        switch await authorization() {
        case .authorized, .provisional, .ephemeral: return true
        case .notDetermined:
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        default: return false
        }
    }

    static func reconcile(_ notices: [Notice]) async throws {
        let center = UNUserNotificationCenter.current()
        let existing = await center.pendingNotificationRequests()
        let owned = existing.filter { $0.identifier.hasPrefix(prefix) || UUID(uuidString: $0.identifier) != nil }
        let reserved = existing.count - owned.count
        let scheduled = notices.compactMap { notice -> (Notice, UNCalendarNotificationTrigger, Date)? in
            let trigger = UNCalendarNotificationTrigger(dateMatching: notice.components, repeats: notice.repeats)
            guard let date = trigger.nextTriggerDate() else { return nil }
            return (notice, trigger, date)
        }
        .sorted { ($0.2, $0.0.id) < ($1.2, $1.0.id) }
        let chosen = scheduled.prefix(max(0, 60 - reserved))
        let ids = Set(chosen.map { $0.0.id })
        let obsolete = owned.map(\.identifier).filter { !ids.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: obsolete)
        let staleDelivered = await center.deliveredNotifications().map { $0.request.identifier }.filter {
            ($0.hasPrefix(prefix) || UUID(uuidString: $0) != nil) && !ids.contains($0)
        }
        center.removeDeliveredNotifications(withIdentifiers: staleDelivered)

        switch await authorization() {
        case .authorized, .provisional, .ephemeral: break
        default: return
        }

        let existingByID = Dictionary(uniqueKeysWithValues: owned.map { ($0.identifier, $0) })
        for (notice, trigger, _) in chosen {
            let request = existingByID[notice.id]
            let priorTrigger = request?.trigger as? UNCalendarNotificationTrigger
            if request?.content.body == notice.message,
               (request?.content.sound == nil) == notice.silent,
               priorTrigger?.dateComponents == trigger.dateComponents,
               priorTrigger?.repeats == notice.repeats { continue }

            let content = UNMutableNotificationContent()
            content.title = "Jalon"
            content.body = notice.message
            content.sound = notice.silent ? nil : .default
            content.userInfo = [trackerKey: notice.trackerID.uuidString]
            try await center.add(UNNotificationRequest(identifier: notice.id, content: content, trigger: trigger))
        }
    }
}
