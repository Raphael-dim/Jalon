import Foundation
import Testing
@testable import Jalon

struct TrackerInsightsTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)
    private let day: TimeInterval = 86_400

    @Test func abstinenceTargetUsesCurrentStreakButKeepsTheEarlierAchievement() throws {
        let tracker = Tracker(name: "Habit", mode: .abstinence, icon: "smoke", tint: "blue",
                              start: now.addingTimeInterval(-11 * day),
                              entries: [Entry(date: now.addingTimeInterval(-2 * day))])
        let insights = TrackerInsights(tracker: tracker, now: now)
        let next = try #require(insights.nextAbstinenceTarget)
        #expect(insights.achievementCount == 9)
        #expect(next.days == 3)
        #expect(next.remaining == day)
        #expect(abs(next.progress - (2.0 / 3.0)) < 0.001)
    }

    @Test func recordGapAndAverageUseDifferentMeasures() {
        let tracker = Tracker(name: "Habit", mode: .abstinence, icon: "smoke", tint: "blue",
                              start: now.addingTimeInterval(-46 * day),
                              entries: [Entry(date: now.addingTimeInterval(-21 * day)),
                                        Entry(date: now.addingTimeInterval(-7 * day))])
        let insights = TrackerInsights(tracker: tracker, now: now)
        #expect(tracker.best(at: now) == 25 * day)
        #expect(insights.remainingToRecord == 18 * day)
        #expect(insights.averageInterval == 19.5 * day)
    }

    @Test func eventReferenceUsesTheMedianAndNeedsTwoPositiveIntervals() {
        let start = now.addingTimeInterval(-20 * day)
        var tracker = Tracker(name: "Event", mode: .elapsed, icon: "clock", tint: "blue", start: start)
        tracker.entries = [Entry(date: start), Entry(date: start.addingTimeInterval(2 * day))]
        #expect(TrackerInsights(tracker: tracker, now: now).typicalInterval == nil)
        tracker.entries += [Entry(date: start.addingTimeInterval(6 * day)), Entry(date: now)]
        let insights = TrackerInsights(tracker: tracker, now: now)
        #expect(insights.distinctIntervals == 3)
        #expect(insights.typicalInterval == 4 * day)
        #expect(insights.achievementCount == 4)
    }

    @Test func completedWeeksExcludeCurrentAndPartialFirstWeek() throws {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let monday = try #require(calendar.date(from: DateComponents(year: 2025, month: 1, day: 6)))
        let tracker = Tracker(name: "Exercise", mode: .activity, icon: "figure.run", tint: "mint",
                              start: monday.addingTimeInterval(-19 * day),
                              entries: [Entry(date: monday), Entry(date: monday.addingTimeInterval(-day)),
                                        Entry(date: monday.addingTimeInterval(-2 * day))])
        let insights = TrackerInsights(tracker: tracker, now: monday, calendar: calendar)
        #expect(insights.finishedWeeks.map(\.count) == [0, 2])
        #expect(insights.weekCount == 1)
        #expect(insights.bestWeek == 2)
        #expect(insights.weeklyAverage == 1)
    }
}
