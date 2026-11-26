import Foundation
import Testing
@testable import Jalon

struct LocalRemindersTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func previouslySavedRemindersStayDailyAndCanBeMadeSelective() throws {
        let legacy = try JSONDecoder().decode(Tracker.Reminder.self, from: Data(#"{"hour":19,"minute":30}"#.utf8))
        var tracker = Tracker(name: "Private goal", mode: .activity, icon: "figure.run", tint: "blue",
                              start: now, reminder: legacy)
        let daily = try #require(LocalReminders.plan(for: [tracker], at: now, thresholds: [1]).first)
        #expect(daily.repeats)
        #expect(daily.components.hour == 19)
        #expect(daily.components.minute == 30)
        #expect(daily.components.weekday == nil)
        #expect(!daily.message.contains(tracker.name))

        tracker.reminder?.weekdays = [2, 4, 6]
        tracker.reminder?.silent = true
        let selected = LocalReminders.plan(for: [tracker], at: now, thresholds: [1])
        #expect(selected.compactMap(\.components.weekday) == [2, 4, 6])
        #expect(selected.map(\.silent) == [true, true, true])
        tracker.archived = true
        #expect(LocalReminders.plan(for: [tracker], at: now, thresholds: [1]).isEmpty)
    }

    @Test func milestonesFollowMostRecentReset() throws {
        let setting = Tracker.Reminder(checkInEnabled: false, milestones: true, silent: true)
        var tracker = Tracker(name: "Private", mode: .abstinence, icon: "circle.dashed", tint: "violet",
                              start: now.addingTimeInterval(-172_800), reminder: setting)
        let before = LocalReminders.plan(for: [tracker], at: now, thresholds: [1, 3])
        #expect(before.count == 1)
        tracker.entries = [Entry(date: now.addingTimeInterval(-60))]
        let after = LocalReminders.plan(for: [tracker], at: now, thresholds: [1, 3])
        #expect(after.count == 2)
        let first = try #require(after.first)
        #expect(!first.repeats)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        #expect(utc.date(from: first.components) == now.addingTimeInterval(86_340))
    }
}
