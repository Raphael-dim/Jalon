import Foundation

struct WidgetSnapshot: Codable, Sendable {
    struct Item: Codable, Sendable, Identifiable {
        var id: UUID
        var title: String
        var icon: String
        var lastDate: Date
        var target: Int?
        var weekDates: [Date]

        func progress(at now: Date) -> Int {
            guard let week = Calendar.current.dateInterval(of: .weekOfYear, for: now) else { return 0 }
            return weekDates.count { $0 >= week.start && $0 <= now }
        }

        var url: URL? { URL(string: "jalon://tracker/\(id.uuidString)") }
    }

    var items: [Item]

    private static var directory: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "JalonAppGroup") as? String else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appending(path: "Widget", directoryHint: .isDirectory)
    }

    static func read() -> Self {
        guard let url = directory?.appending(path: "snapshot.json"),
              let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(Self.self, from: data) else { return Self(items: []) }
        return snapshot
    }

    func write() throws {
        guard var directory = Self.directory else { return }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        let file = directory.appending(path: "snapshot.json")
        do {
            try JSONEncoder().encode(self).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }
}
