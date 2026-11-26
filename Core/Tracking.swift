import Foundation

enum TrackingMode: String, Codable, CaseIterable, Identifiable {
    case abstinence, activity, elapsed

    var id: Self { self }
    var title: String {
        switch self {
        case .abstinence: String(localized: "Habit to quit")
        case .activity: String(localized: "Recurring goal")
        case .elapsed: String(localized: "Time since an event")
        }
    }
    var action: String {
        switch self {
        case .abstinence: String(localized: "Log a slip")
        case .activity: String(localized: "Log a session")
        case .elapsed: String(localized: "Log an event")
        }
    }
}

struct Prompt: Codable, Hashable {
    enum Kind: String, Codable { case choice, quantity }

    struct Choice: Codable, Hashable, Identifiable {
        var id: String
        var title: String
        var icon: String
    }

    var kind: Kind
    var title: String
    var unit: String?
    var choices: [Choice]?
    var presentation: Presentation?

    enum Presentation: String, Codable { case drinkCount }

    // Older journals identify the drinks prompt by its original unit.
    var showsDrinkCount: Bool { presentation == .drinkCount || unit == "verres" }

    fileprivate var localized: Self {
        var copy = self
        copy.title = String(localized: String.LocalizationValue(title))
        copy.unit = unit.map { String(localized: String.LocalizationValue($0)) }
        copy.choices = choices?.map { choice in
            var copy = choice
            copy.title = String(localized: String.LocalizationValue(choice.title))
            return copy
        }
        return copy
    }
}

struct Preset: Codable, Identifiable, Hashable {
    enum Category: String, Codable, CaseIterable, Identifiable {
        case movement, learning, wellbeing, daily

        var id: Self { self }
        var title: String {
            switch self {
            case .movement: String(localized: "Sports and movement")
            case .learning: String(localized: "Learning and creativity")
            case .wellbeing: String(localized: "Well-being and routines")
            case .daily: String(localized: "Daily life")
            }
        }
    }

    var id: String
    var name: String
    var mode: TrackingMode
    var icon: String
    var tint: String
    var category: Category?
    var weeklyTarget: Int?
    var prompts: [Prompt]

    var localizedName: String { String(localized: String.LocalizationValue(name)) }
    var localizedPrompts: [Prompt] { prompts.map(\.localized) }
}

struct Catalog: Decodable {
    struct Motion: Decodable {
        var response: Double
        var damping: Double
        var fillDuration: Double
        var pressScale: Double
    }

    var version: Int
    var motion: Motion
    var presets: [Preset]
    var milestones: [Int]
    var activityMilestones: [Int]
    var eventMilestones: [Int]

    static let bundled: Catalog = {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let catalog = try? JSONDecoder().decode(Catalog.self, from: data),
              catalog.version == 1 else {
            preconditionFailure("The app bundle must contain the version 1 catalog.")
        }
        return catalog
    }()
}

struct Entry: Codable, Identifiable, Hashable {
    var id = UUID()
    var date = Date.now
    var note = ""
    var choice: Prompt.Choice?
    var quantity: Double?

    var isValid: Bool {
        Tracker.validDateRange.contains(date) &&
            (quantity.map { $0.isFinite && $0 > 0 } ?? true)
    }
}

struct Tracker: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var mode: TrackingMode
    var icon: String
    var tint: String
    var start: Date
    var weeklyTarget = 3
    var reminder: Reminder?
    var entries: [Entry] = []
    var prompts: [Prompt] = []
    var archived = false

    struct Reminder: Codable, Hashable {
        var hour = 20
        var minute = 0
        // Optional fields keep existing journal exports readable.
        var weekdays: [Int]?
        var checkInEnabled: Bool?
        var milestones: Bool?
        var silent: Bool?

        var days: Set<Int> { Set(weekdays ?? Array(1...7)) }
        var hasCheckIn: Bool { checkInEnabled ?? true }
        var hasMilestones: Bool { milestones ?? false }

        var isValid: Bool {
            (0..<24).contains(hour) && (0..<60).contains(minute) &&
                days.isSubset(of: Set(1...7)) && (!hasCheckIn || !days.isEmpty)
        }
    }

    func displayName(discreet: Bool) -> String {
        discreet ? String(localized: "Private tracker") : name
    }

    var history: [Entry] { entries.sorted { $0.date > $1.date } }
    var lastDate: Date { max(start, history.first?.date ?? start) }

    func elapsed(at now: Date) -> TimeInterval { max(0, now.timeIntervalSince(lastDate)) }

    func weekCount(at now: Date, calendar: Calendar = .current) -> Int {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return entries.count { $0.date >= interval.start && $0.date <= now }
    }

    func completedIntervals(at now: Date) -> [(entry: Entry, duration: TimeInterval)] {
        let ordered = history.reversed().filter { $0.date >= start && $0.date <= now }
        let preceding = [start] + ordered.map(\.date)
        return zip(preceding, ordered).map { date, entry in
            (entry, entry.date.timeIntervalSince(date))
        }
    }

    func intervals(at now: Date) -> [TimeInterval] {
        completedIntervals(at: now).map(\.duration)
    }

    func best(at now: Date) -> TimeInterval { max(elapsed(at: now), intervals(at: now).max() ?? 0) }

    func weeklyCounts(at now: Date, calendar: Calendar = .current) -> [(date: Date, count: Int)] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return [] }
        return (-7...0).compactMap { index in
            guard let start = calendar.date(byAdding: .weekOfYear, value: index, to: week.start),
                  let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start) else { return nil }
            return (start, entries.count { $0.date >= start && $0.date < end && $0.date <= now })
        }
    }

    static let validDateRange = Date(timeIntervalSince1970: -2_208_988_800)...Date(timeIntervalSince1970: 7_258_118_400)

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            (1...99).contains(weeklyTarget) &&
            Self.validDateRange.contains(start) &&
            Set(entries.map(\.id)).count == entries.count &&
            entries.allSatisfy { $0.isValid && $0.date >= start } &&
            (reminder?.isValid ?? true)
    }
}

enum TrackerOrder: String, Codable, CaseIterable {
    case manual, name, recent, longest

    var title: String {
        switch self {
        case .manual: String(localized: "Custom")
        case .name: String(localized: "Name")
        case .recent: String(localized: "Latest entry")
        case .longest: String(localized: "Longest duration")
        }
    }
}

struct Journal: Codable {
    var version = 1
    var trackers: [Tracker] = []
    var order = TrackerOrder.manual
    var locked = false
    var discreet = false

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> Self {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let journal = try decoder.decode(Self.self, from: data)
        guard journal.version == 1,
              Set(journal.trackers.map(\.id)).count == journal.trackers.count,
              journal.trackers.allSatisfy(\.isValid) else { throw CocoaError(.fileReadCorruptFile) }
        return journal
    }
}
