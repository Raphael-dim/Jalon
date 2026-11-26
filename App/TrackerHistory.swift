import SwiftUI

struct TrackerHistory: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.calendar) private var calendar
    @State private var selected: Entry?
    @State private var editingStart = false
    let id: UUID

    var body: some View {
        Group {
            if let tracker = store.journal.trackers.first(where: { $0.id == id }) {
                history(tracker)
                    .sheet(item: $selected) { entry in
                        EntryEditor(tracker: tracker, entry: entry)
                    }
                    .sheet(isPresented: $editingStart) {
                        NavigationStack {
                            TrackerEditor(tracker: tracker, isNew: false) { editingStart = false }
                                .toolbar {
                                    ToolbarItem(placement: .cancellationAction) {
                                        Button("Cancel") { editingStart = false }
                                    }
                                }
                        }
                    }
            } else {
                ContentUnavailableView("Tracker not found", systemImage: "questionmark.folder")
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func history(_ tracker: Tracker) -> some View {
        let entriesByMonth = Dictionary(grouping: tracker.history) { entry in
            calendar.dateInterval(of: .month, for: entry.date)?.start ?? entry.date
        }
        let durations = Dictionary(uniqueKeysWithValues: tracker.completedIntervals(at: .now).map { ($0.entry.id, $0.duration) })
        return List {
            if tracker.entries.isEmpty {
                Text("No entries recorded.").foregroundStyle(.secondary)
            }
            ForEach(entriesByMonth.keys.sorted(by: >), id: \.self) { month in
                let entries = entriesByMonth[month, default: []]
                Section {
                    ForEach(entries) { entry in
                        Button { selected = entry } label: {
                            historyRow(entry, tracker: tracker, duration: durations[entry.id])
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    HStack {
                        Text(month, format: .dateTime.month(.wide).year())
                        Spacer()
                        Text(entries.count, format: .number).monospacedDigit()
                    }
                }
            }
            Section {
                Button { editingStart = true } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Start date").font(.subheadline.weight(.semibold))
                            Text(tracker.start, format: .dateTime.day().month(.wide).year().hour().minute())
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "pencil").foregroundStyle(.secondary).accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func historyRow(_ entry: Entry, tracker: Tracker, duration: TimeInterval?) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.date, format: .dateTime.day().month(.wide).year().hour().minute())
                    .font(.subheadline.weight(.semibold))
                if tracker.mode != .activity, let duration {
                    Text(DurationLabel.text(duration)).font(.caption.monospacedDigit())
                        .foregroundStyle(Palette.accent)
                        .accessibilityLabel("Previous interval: \(DurationLabel.text(duration))")
                }
                let details = entryDetails(entry, for: tracker)
                if !details.isEmpty { Text(details).font(.subheadline).foregroundStyle(.secondary) }
                if !entry.note.isEmpty { Text(entry.note).foregroundStyle(.secondary).lineLimit(3) }
            }
            Spacer()
            Image(systemName: "pencil").font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
        }
        .padding(.vertical, 7)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func entryDetails(_ entry: Entry, for tracker: Tracker) -> String {
        let unit = tracker.prompts.first { $0.kind == .quantity }?.unit ?? ""
        let quantity = entry.quantity.map { String(localized: "\($0.formatted()) \(unit)") }
        return [entry.choice?.title, quantity].compactMap { $0 }.joined(separator: " · ")
    }
}
