import SwiftUI
import LocalAuthentication
import UserNotifications

@main
struct JalonApp: App {
    @State private var store = JournalStore()
    @UIApplicationDelegateAdaptor(ReminderDelegate.self) private var reminderDelegate

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environmentObject(reminderDelegate)
                .tint(Palette.accent)
        }
    }
}

struct RootView: View {
    @Environment(JournalStore.self) private var store
    @EnvironmentObject private var reminderDelegate: ReminderDelegate
    @Environment(\.scenePhase) private var phase
    @State private var unlocked = false
    @State private var authError = false
    @State private var authenticationContext: LAContext?
    @State private var attemptedAutomaticUnlock = false
    @State private var tab = "today"
    @State private var path: [UUID] = []

    var body: some View {
        Group {
            if store.loadFailed {
                ContentUnavailableView("Journal unavailable", systemImage: "exclamationmark.lock",
                                       description: Text("Close and reopen Jalon after unlocking your iPhone."))
            } else if store.journal.locked && !unlocked {
                VStack(spacing: 22) {
                    TrackerGlyph(icon: "lock.fill", tint: Palette.mist)
                    Text("Journal locked").font(.title.bold())
                    Button("Unlock", systemImage: "faceid") {
                        unlock()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(authenticationContext != nil)
                    if authError { Text("Authentication failed. Try again.").foregroundStyle(.secondary) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Palette.paper)
            } else {
                TabView(selection: $tab) {
                    Tab("Trackers", systemImage: "square.grid.2x2", value: "today") {
                        NavigationStack(path: $path) {
                            Dashboard()
                                .navigationDestination(for: UUID.self) { TrackerDetail(id: $0) }
                        }
                    }
                    Tab("Calendar", systemImage: "calendar", value: "calendar") {
                        NavigationStack {
                            CalendarOverview()
                                .navigationDestination(for: UUID.self) { TrackerDetail(id: $0) }
                        }
                    }
                    Tab("Statistics", systemImage: "chart.bar.xaxis", value: "stats") {
                        NavigationStack {
                            OverviewStats()
                                .navigationDestination(for: UUID.self) { TrackerDetail(id: $0) }
                        }
                    }
                    Tab("Settings", systemImage: "gearshape", value: "settings") {
                        NavigationStack { SettingsView(onLockEnabled: { unlocked = true }) }
                    }
                }
            }
        }
        .privacySensitive(store.journal.locked)
        .overlay {
            if store.journal.locked && phase != .active {
                Palette.paper.ignoresSafeArea()
                    .overlay {
                        Image(systemName: "lock")
                            .font(.title2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityHidden(true)
            }
        }
        .task(id: phase) {
            if phase == .active { store.refreshReminders() }
        }
        .onChange(of: phase, initial: true) { _, next in
            if next == .background {
                authenticationContext?.invalidate()
                authenticationContext = nil
                unlocked = false
                authError = false
                attemptedAutomaticUnlock = false
            } else if next == .active && store.journal.locked && !unlocked && !attemptedAutomaticUnlock {
                attemptedAutomaticUnlock = true
                unlock()
            }
        }
        .onReceive(reminderDelegate.$trackerID) { id in
            if let id { showTracker(id) }
        }
        .onOpenURL { url in
            guard url.scheme == "jalon", url.host == "tracker",
                  let id = UUID(uuidString: url.lastPathComponent) else { return }
            showTracker(id)
        }
        .alert("Jalon", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
            Button("OK") { store.error = nil }
        } message: {
            Text(store.error ?? "")
        }
    }

    private func showTracker(_ id: UUID) {
        guard store.active.contains(where: { $0.id == id }) else { return }
        tab = "today"
        path = [id]
    }

    private func unlock() {
        guard authenticationContext == nil else { return }
        let context = LAContext()
        authenticationContext = context
        authError = false
        Task {
            let reason = String(localized: "Open your Jalon journal")
            let authenticated = (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
            guard authenticationContext === context else { return }
            authenticationContext = nil
            unlocked = authenticated
            authError = !authenticated
        }
    }
}


@MainActor
final class ReminderDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    @Published private(set) var trackerID: UUID?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let request = response.notification.request
        let raw = (request.content.userInfo[LocalReminders.trackerKey] as? String) ?? request.identifier
        guard let id = UUID(uuidString: raw) else { return }
        await MainActor.run { trackerID = id }
    }
}
