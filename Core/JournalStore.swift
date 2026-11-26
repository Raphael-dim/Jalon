import Foundation
import Observation
import WidgetKit

@MainActor @Observable
final class JournalStore {
    private(set) var journal = Journal()
    private(set) var loadFailed = false
    var error: String?
    private let fileURL: URL
    private var reminderRefreshPending = false
    private var syncingReminders = false

    init() {
        let directory = URL.applicationSupportDirectory.appending(path: "Jalon", directoryHint: .isDirectory)
        fileURL = directory.appending(path: "journal.json")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var securedDirectory = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try securedDirectory.setResourceValues(values)
            if FileManager.default.fileExists(atPath: fileURL.path) {
                journal = try Journal.decode(Data(contentsOf: fileURL))
            }
            refreshWidget()
        } catch {
            loadFailed = true
            self.error = String(localized: "Unable to open the local journal. Unlock your iPhone, then reopen Jalon.")
        }
    }

    var active: [Tracker] {
        let active = journal.trackers.filter { !$0.archived }
        switch journal.order {
        case .manual: return active
        case .name: return active.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .recent: return active.sorted { $0.lastDate > $1.lastDate }
        case .longest: return active.sorted { $0.lastDate < $1.lastDate }
        }
    }

    func update(_ change: (inout Journal) -> Void) -> Bool {
        guard !loadFailed else { return false }
        var candidate = journal
        change(&candidate)
        let remindersChanged = reminderPlan(for: journal) != reminderPlan(for: candidate)
        do {
            let data = try candidate.encoded()
            try Data.writeProtected(data, to: fileURL)
            journal = candidate
            if remindersChanged { refreshReminders() }
            refreshWidget()
            return true
        } catch {
            self.error = String(localized: "Unable to save changes on this iPhone.")
            return false
        }
    }

    func save(_ tracker: Tracker) -> Bool {
        guard tracker.isValid else {
            error = String(localized: "Check the name and dates of the tracker.")
            return false
        }
        return update { journal in
            if let index = journal.trackers.firstIndex(where: { $0.id == tracker.id }) {
                journal.trackers[index] = tracker
            } else {
                journal.trackers.append(tracker)
            }
        }
    }

    private func reminderPlan(for journal: Journal) -> [LocalReminders.Notice] {
        LocalReminders.plan(for: journal.trackers, at: .now, thresholds: Catalog.bundled.milestones)
    }

    func refreshReminders() {
        guard !loadFailed else { return }
        reminderRefreshPending = true
        guard !syncingReminders else { return }
        syncingReminders = true
        Task {
            defer { syncingReminders = false }
            while reminderRefreshPending {
                reminderRefreshPending = false
                do {
                    try await LocalReminders.reconcile(reminderPlan(for: journal))
                } catch {
                    self.error = String(localized: "Some notifications could not be scheduled.")
                }
            }
        }
    }

    private func refreshWidget() {
        #if JALON_WIDGETS
        let now = Date.now
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let items = journal.locked ? [] : active.map { tracker in
            WidgetSnapshot.Item(
                id: tracker.id,
                title: tracker.displayName(discreet: journal.discreet),
                icon: journal.discreet ? "circle.dashed" : tracker.icon,
                lastDate: min(tracker.lastDate, now),
                target: tracker.mode == .activity ? tracker.weeklyTarget : nil,
                weekDates: tracker.mode == .activity ? tracker.entries.map(\.date).filter { $0 >= weekStart } : []
            )
        }
        do {
            try WidgetSnapshot(items: items).write()
        } catch {
            self.error = String(localized: "The journal was saved, but the widget could not be updated.")
        }
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    func replace(with imported: Journal) -> Bool {
        update {
            $0.trackers = imported.trackers
            $0.order = imported.order
        }
    }
}

private extension Data {
    static func writeProtected(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
