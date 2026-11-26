import SwiftUI

struct CalendarOverview: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.calendar) private var calendar
    @State private var filter: UUID?
    @State private var selected = Date.now

    var body: some View {
        ScrollView {
            if store.active.isEmpty {
                ContentUnavailableView("No trackers", systemImage: "calendar",
                                       description: Text("Create a tracker to see its entries here."))
            } else {
                let trackers = store.active.filter { filter == nil || $0.id == filter }
                VStack(alignment: .leading, spacing: 16) {
                    if store.active.count > 1 {
                        Picker("Tracker", selection: $filter) {
                            Text("All trackers").tag(nil as UUID?)
                            ForEach(store.active) { tracker in
                                Text(tracker.displayName(discreet: store.journal.discreet)).tag(Optional(tracker.id))
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    JournalMonthGrid(dates: trackers.flatMap { $0.entries.map(\.date) }, selected: $selected)
                    Text(selected, format: .dateTime.weekday(.wide).day().month(.wide))
                        .font(.headline)
                    let rows = dayEntries(in: trackers)
                    if rows.isEmpty {
                        Card { Text("No entries on this day.").foregroundStyle(.secondary) }
                    }
                    ForEach(rows) { row in
                        NavigationLink(value: row.tracker.id) {
                            Card {
                                HStack(spacing: 12) {
                                    TrackerGlyph(icon: store.journal.discreet ? "circle.dashed" : row.tracker.icon,
                                                 tint: Palette.tint(row.tracker.tint))
                                    Text(row.tracker.displayName(discreet: store.journal.discreet))
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(row.entry.date, format: .dateTime.hour().minute())
                                        .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                        .accessibilityHidden(true)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
                .frame(maxWidth: 580)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("Calendar")
        .onChange(of: store.active.map(\.id)) { _, active in
            if let filter, !active.contains(filter) { self.filter = nil }
        }
    }

    private func dayEntries(in trackers: [Tracker]) -> [DayEntry] {
        trackers.flatMap { tracker in
            tracker.entries.filter { calendar.isDate($0.date, inSameDayAs: selected) }
                .map { DayEntry(tracker: tracker, entry: $0) }
        }
        .sorted { $0.entry.date > $1.entry.date }
    }

    private struct DayEntry: Identifiable {
        let tracker: Tracker
        let entry: Entry
        var id: String { "\(tracker.id)-\(entry.id)" }
    }
}

struct JournalMonthGrid: View {
    let dates: [Date]
    var selected: Binding<Date>?
    @Environment(\.calendar) private var calendar
    @State private var month = Date.now
    @State private var localSelection: Date?

    var body: some View {
        let counts = Dictionary(grouping: dates) { calendar.startOfDay(for: $0) }.mapValues(\.count)
        Card {
            VStack(spacing: 10) {
                HStack {
                    Button("Previous month", systemImage: "chevron.left") { move(-1) }
                        .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                    Spacer()
                    Text(month, format: .dateTime.month(.wide).year()).font(.headline)
                    Spacer()
                    Button("Next month", systemImage: "chevron.right") { move(1) }
                        .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                }
                let symbols = calendar.veryShortStandaloneWeekdaySymbols
                let offset = calendar.firstWeekday - 1
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 5) {
                    ForEach(0..<7, id: \.self) { i in
                        Text(symbols[(i + offset) % 7]).font(.caption.bold()).foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    ForEach(Array(days.enumerated()), id: \.offset) { _, date in
                        if let date {
                            day(date, count: counts[date, default: 0])
                        } else {
                            Color.clear.frame(height: 42).accessibilityHidden(true)
                        }
                    }
                }
                if selected == nil, let localSelection {
                    let count = counts[calendar.startOfDay(for: localSelection), default: 0]
                    Text(count == 0 ? String(localized: "No entries on this day") : countLabel(count))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func day(_ date: Date, count: Int) -> some View {
        let isSelected = (selected?.wrappedValue ?? localSelection).map { calendar.isDate($0, inSameDayAs: date) } ?? false
        return Button { select(date) } label: {
            VStack(spacing: 3) {
                Text(calendar.component(.day, from: date), format: .number)
                    .font(.subheadline.monospacedDigit())
                Circle().fill(count > 0 ? Palette.accent : .clear).frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(isSelected ? Palette.accent.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(date, format: .dateTime.day().month().year()))
        .accessibilityValue(countLabel(count))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var days: [Date?] {
        guard let first = calendar.dateInterval(of: .month, for: month)?.start,
              let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let offset = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: offset) + range.map {
            calendar.date(byAdding: .day, value: $0 - 1, to: first)
        }
    }

    private func countLabel(_ count: Int) -> String { String(localized: "\(count) entries") }

    private func select(_ date: Date) {
        if let selected { selected.wrappedValue = date } else { localSelection = date }
    }

    private func move(_ delta: Int) {
        guard let next = calendar.date(byAdding: .month, value: delta, to: month) else { return }
        month = next
        if selected != nil, let first = calendar.dateInterval(of: .month, for: next)?.start {
            select(first)
        } else {
            localSelection = nil
        }
    }
}
