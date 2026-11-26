import Foundation

struct TrackerInsights {
    let tracker: Tracker
    let now: Date
    let calendar: Calendar

    init(tracker: Tracker, now: Date, calendar: Calendar = .current) {
        self.tracker = tracker
        self.now = now
        self.calendar = calendar
    }

    var intervalSamples: [TimeInterval] { tracker.intervals(at: now) }

    var averageInterval: TimeInterval? {
        let intervals = intervalSamples
        guard !intervals.isEmpty else { return nil }
        return intervals.reduce(0, +) / Double(intervals.count)
    }

    var typicalInterval: TimeInterval? {
        let intervals = intervalSamples.filter { $0 > 0 }.sorted()
        guard intervals.count >= 2 else { return nil }
        let middle = intervals.count / 2
        if intervals.count.isMultiple(of: 2) { return (intervals[middle - 1] + intervals[middle]) / 2 }
        return intervals[middle]
    }

    var distinctIntervals: Int { intervalSamples.count { $0 > 0 } }

    var entriesInLast30Days: Int {
        guard let cutoff = calendar.date(byAdding: .day, value: -30, to: now) else { return 0 }
        return tracker.entries.count { $0.date > cutoff && $0.date <= now }
    }

    var total: Int { tracker.entries.count { $0.date <= now } }

    var weekCount: Int { tracker.weekCount(at: now, calendar: calendar) }

    var weekEnd: Date? { calendar.dateInterval(of: .weekOfYear, for: now)?.end }

    var remainingToRecord: TimeInterval {
        tracker.best(at: now) - tracker.elapsed(at: now)
    }

    var weeklyAverage: Double? {
        let weeks = finishedWeeks
        guard !weeks.isEmpty else { return nil }
        return Double(weeks.reduce(0) { $0 + $1.count }) / Double(weeks.count)
    }

    var quantities: [Double] {
        tracker.entries.filter { $0.date <= now }.compactMap(\.quantity)
    }

    var weeks: [(date: Date, count: Int)] { tracker.weeklyCounts(at: now, calendar: calendar) }

    var finishedWeeks: [(date: Date, count: Int)] {
        guard let current = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }
        return weeks.filter { $0.date >= tracker.start && $0.date < current }
    }

    var bestWeek: Int {
        let grouped = Dictionary(grouping: tracker.entries.filter { $0.date <= now }) {
            calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start
        }
        return grouped.values.map(\.count).max() ?? 0
    }

    var achievementCount: Int {
        if tracker.mode == .abstinence {
            return Int(tracker.best(at: now) / 86_400)
        }
        return total
    }

    var achievementThresholds: [Int] {
        switch tracker.mode {
        case .abstinence: Catalog.bundled.milestones
        case .activity: Catalog.bundled.activityMilestones
        case .elapsed: Catalog.bundled.eventMilestones
        }
    }

    func achievementTitle(_ count: Int) -> String {
        switch tracker.mode {
        case .abstinence: String(localized: "\(count) days without a slip")
        case .activity: String(localized: "\(count) sessions recorded")
        case .elapsed: String(localized: "\(count) events recorded")
        }
    }

    var nextAbstinenceTarget: (days: Int, remaining: TimeInterval, progress: Double)? {
        let elapsed = tracker.elapsed(at: now)
        guard let days = Catalog.bundled.milestones.first(where: { Double($0) * 86_400 > elapsed }) else { return nil }
        let target = Double(days) * 86_400
        return (days, target - elapsed, elapsed / target)
    }
}
