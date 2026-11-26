import Foundation
import Testing
@testable import Jalon

struct TrackingTests {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func backdatedEntriesAndDeletionRecalculateTheCounter() {
        var tracker = Tracker(name: "Alcohol", mode: .abstinence, icon: "wineglass", tint: "orange", start: start)
        let earlier = Entry(date: start.addingTimeInterval(7200))
        let latest = Entry(date: start.addingTimeInterval(10_800))
        tracker.entries = [latest, earlier]
        let now = start.addingTimeInterval(14_400)
        #expect(tracker.elapsed(at: now) == 3600)
        #expect(tracker.intervals(at: now) == [7200, 3600])
        tracker.entries.removeAll { $0.id == latest.id }
        #expect(tracker.elapsed(at: now) == 7200)
        #expect(tracker.best(at: now) == 7200)
    }

    @Test func goalsRespectTheLocalWeek() throws {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        let now = try #require(calendar.date(from: DateComponents(year: 2025, month: 1, day: 6, hour: 0, minute: 5)))
        var tracker = Tracker(name: "Running", mode: .activity, icon: "figure.run", tint: "blue", start: start)
        tracker.entries = [Entry(date: now.addingTimeInterval(-600)), Entry(date: now), Entry(date: now.addingTimeInterval(600))]
        #expect(tracker.weekCount(at: now, calendar: calendar) == 1)
        #expect(tracker.weeklyCounts(at: now, calendar: calendar).suffix(2).map(\.count) == [1, 1])
    }

    @Test func portableJournalPreservesPromptsAndRejectsDuplicateIDs() throws {
        let alcohol = try #require(Catalog.bundled.presets.first { $0.id == "alcohol" })
        let drink = try #require(alcohol.prompts.first?.choices?.first)
        let tracker = Tracker(name: alcohol.name, mode: alcohol.mode, icon: alcohol.icon, tint: alcohol.tint,
                              start: start, entries: [Entry(date: start, note: "Dinner", choice: drink, quantity: 2)],
                              prompts: alcohol.prompts)
        let journal = Journal(trackers: [tracker])
        #expect(try Journal.decode(journal.encoded()).trackers == [tracker])
        #expect(throws: CocoaError.self) {
            try Journal.decode(Journal(trackers: [tracker, tracker]).encoded())
        }
    }
}
