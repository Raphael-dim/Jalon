import SwiftUI
import UserNotifications

struct ReminderSettings: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var authorization: UNAuthorizationStatus?

    var body: some View {
        List {
            if authorization == .denied {
                Section {
                    Button("Allow notifications in Settings", systemImage: "arrow.up.right") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                }
            }
            Section {
                ForEach(store.active) { tracker in
                    NavigationLink {
                        ReminderEditor(tracker: tracker)
                    } label: {
                        HStack {
                            Text(tracker.displayName(discreet: store.journal.discreet))
                            Spacer()
                            Text(tracker.reminder == nil ? String(localized: "Off") : String(localized: "On"))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                if store.active.isEmpty {
                    Text("Create a tracker to set up reminders.").foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Notifications")
        .task(id: phase) {
            if phase == .active { authorization = await LocalReminders.authorization() }
        }
    }
}

struct ReminderEditor: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @State private var checkIn: Bool
    @State private var milestones: Bool
    @State private var silent: Bool
    @State private var days: Set<Int>
    @State private var time: Date
    @State private var saving = false
    @State private var denied = false
    let tracker: Tracker

    init(tracker: Tracker) {
        self.tracker = tracker
        let reminder = tracker.reminder ?? Tracker.Reminder()
        _checkIn = State(initialValue: tracker.reminder?.hasCheckIn ?? false)
        _milestones = State(initialValue: reminder.hasMilestones && tracker.mode == .abstinence)
        _silent = State(initialValue: reminder.silent ?? (tracker.reminder == nil))
        _days = State(initialValue: tracker.reminder?.days ?? Self.suggestedDays(for: tracker.mode))
        _time = State(initialValue: Calendar.current.date(bySettingHour: reminder.hour, minute: reminder.minute,
                                                         second: 0, of: .now) ?? .now)
    }

    var body: some View {
        Form {
            Section {
                Toggle("Check-in reminder", isOn: $checkIn)
                if checkIn {
                    DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    ForEach(orderedDays, id: \.self) { day in
                        Toggle(calendar.standaloneWeekdaySymbols[day - 1], isOn: Binding(
                            get: { days.contains(day) },
                            set: { enabled in
                                if enabled { days.insert(day) } else { days.remove(day) }
                            }
                        ))
                    }
                }
            } footer: {
                if checkIn && days.isEmpty { Text("Select at least one day.") }
            }
            if tracker.mode == .abstinence {
                Section {
                    Toggle("Abstinence milestones", isOn: $milestones)
                } footer: {
                    Text("A slip resets the dates of upcoming milestones.")
                }
            }
            if checkIn || milestones {
                Section {
                    Toggle("Silent reminders", isOn: $silent)
                } footer: {
                    Text("Notifications stay discreet on the Lock Screen. Tap one to open its tracker.")
                }
            }
            if denied {
                Section {
                    Button("Open iOS Settings", systemImage: "arrow.up.right") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                } footer: {
                    Text("Jalon notifications are off in iOS.")
                }
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || (checkIn && days.isEmpty))
            }
        }
        .task(id: phase) {
            if phase == .active { denied = await LocalReminders.authorization() == .denied }
        }
    }

    private var orderedDays: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 } }

    private static func suggestedDays(for mode: TrackingMode) -> Set<Int> {
        switch mode {
        case .activity: [2, 4, 6]
        case .abstinence: Set(1...7)
        case .elapsed: [1]
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        do {
            if checkIn || milestones {
                guard try await LocalReminders.requestPermission() else {
                    denied = true
                    return
                }
            }
            guard var updated = store.active.first(where: { $0.id == tracker.id }) else {
                dismiss()
                return
            }
            let parts = calendar.dateComponents([.hour, .minute], from: time)
            updated.reminder = checkIn || milestones ? .init(
                hour: parts.hour ?? 20, minute: parts.minute ?? 0,
                weekdays: days.sorted(), checkInEnabled: checkIn, milestones: milestones, silent: silent
            ) : nil
            if store.save(updated) {
                store.refreshReminders()
                dismiss()
            }
        } catch {
            store.error = String(localized: "Unable to enable notifications.")
        }
    }
}
