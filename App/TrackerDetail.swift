import SwiftUI

struct TrackerDetail: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var deleting = false

    let id: UUID

    private enum Sheet: Identifiable {
        case entry, edit, reminder

        var id: String {
            switch self {
            case .entry: "entry"
            case .edit: "edit"
            case .reminder: "reminder"
            }
        }
    }

    var body: some View {
        Group {
            if let tracker = store.journal.trackers.first(where: { $0.id == id }) {
                detail(tracker)
            } else {
                ContentUnavailableView("Tracker not found", systemImage: "questionmark.folder")
            }
        }
    }

    private func detail(_ tracker: Tracker) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(alignment: .leading, spacing: 20) {
                        TrackerSummary(tracker: tracker, discreet: store.journal.discreet, now: context.date)
                        if !tracker.archived {
                            Button { sheet = .entry } label: {
                                Label(tracker.mode.action, systemImage: "plus")
                                    .font(.headline).frame(maxWidth: .infinity, minHeight: 46)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        TrackerKeyStats(tracker: tracker, snapshotDate: context.date)
                    }
                }
                NextMilestoneCard(tracker: tracker)
                Card {
                    VStack(spacing: 0) {
                        NavigationLink {
                            TrackerHistory(id: tracker.id)
                        } label: {
                            detailLink("History", icon: "list.bullet", value: tracker.entries.count.formatted())
                        }
                        .accessibilityIdentifier("tracker-history")
                        Divider()
                        NavigationLink {
                            TrackerProgress(id: tracker.id)
                        } label: {
                            detailLink("Progress", icon: "chart.bar.xaxis")
                        }
                        .accessibilityIdentifier("tracker-progress")
                        Divider()
                        NavigationLink {
                            TrackerCalendar(id: tracker.id)
                        } label: {
                            detailLink("Calendar", icon: "calendar")
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
            .frame(maxWidth: 580)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle(tracker.displayName(discreet: store.journal.discreet))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Options", systemImage: "ellipsis.circle") {
                    Button("Edit", systemImage: "pencil") { sheet = .edit }
                    if !tracker.archived {
                        Button("Notifications", systemImage: "bell") { sheet = .reminder }
                    }
                    Button(tracker.archived ? String(localized: "Restore") : String(localized: "Archive"), systemImage: "archivebox") {
                        var copy = tracker
                        copy.archived.toggle()
                        if store.save(copy) {
                            dismiss()
                        }
                    }
                    Button("Delete tracker", systemImage: "trash", role: .destructive) { deleting = true }
                }
            }
        }
        .sheet(item: $sheet) { destination in
            switch destination {
            case .entry: EntryEditor(tracker: tracker)
            case .edit:
                NavigationStack {
                    TrackerEditor(tracker: tracker, isNew: false) { sheet = nil }
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { sheet = nil } } }
                }
            case .reminder:
                NavigationStack {
                    ReminderEditor(tracker: tracker)
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { sheet = nil } } }
                }
            }
        }
        .confirmationDialog("Delete the tracker and its history?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if store.update({ $0.trackers.removeAll { $0.id == tracker.id } }) {
                    dismiss()
                }
            }
        }
    }

    private func detailLink(_ title: LocalizedStringKey, icon: String, value: String? = nil) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title).font(.body.weight(.medium))
            Spacer()
            if let value {
                Text(value).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}

private struct TrackerSummary: View {
    let tracker: Tracker
    let discreet: Bool
    let now: Date
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 44

    var body: some View {
        let activity = tracker.mode == .activity
        let count = tracker.weekCount(at: now)
        let tint = Palette.tint(tracker.tint)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(summaryTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.78))
                Spacer()
                TrackerGlyph(icon: discreet ? "circle.dashed" : tracker.icon, tint: tint,
                             motion: tracker.glyphMotion)
            }
            Text(activity ? String(localized: "\(count) / \(tracker.weeklyTarget)") : DurationLabel.text(tracker.elapsed(at: now)))
                .font(.system(size: numberSize, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.55)
                .lineLimit(1)
                .contentTransition(.numericText())
            if activity {
                Text("Sessions this week")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.78))
            } else {
                Text("Since \(tracker.lastDate.formatted(.dateTime.day().month().year()))")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.78))
            }
        }
        .padding(22)
        .foregroundStyle(.white)
        .background(Palette.ink.gradient, in: RoundedRectangle(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }

    private var summaryTitle: String {
        switch tracker.mode {
        case .abstinence: String(localized: "Time without a slip")
        case .activity: String(localized: "Weekly goal")
        case .elapsed: String(localized: "Elapsed time")
        }
    }
}

private struct TrackerProgress: View {
    @Environment(JournalStore.self) private var store
    let id: UUID

    var body: some View {
        ScrollView {
            if let tracker = store.journal.trackers.first(where: { $0.id == id }) {
                VStack(alignment: .leading, spacing: 20) {
                    TrackerStats(tracker: tracker)
                    Milestones(tracker: tracker)
                }
                .padding(20)
                .frame(maxWidth: 580)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("Progress")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct TrackerCalendar: View {
    @Environment(JournalStore.self) private var store
    let id: UUID

    var body: some View {
        ScrollView {
            if let tracker = store.journal.trackers.first(where: { $0.id == id }) {
                JournalMonthGrid(dates: tracker.entries.map(\.date))
                    .padding(20)
                    .frame(maxWidth: 580)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("Calendar")
        .navigationBarTitleDisplayMode(.inline)
    }
}
