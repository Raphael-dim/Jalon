import LocalAuthentication
import SwiftUI
import UniformTypeIdentifiers

struct OverviewStats: View {
    @Environment(JournalStore.self) private var store

    var body: some View {
        ScrollView {
            if store.active.isEmpty {
                ContentUnavailableView("No statistics yet", systemImage: "chart.bar.xaxis",
                                       description: Text("Create a tracker to see your progress here."))
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(store.active) { tracker in
                        NavigationLink(value: tracker.id) {
                            TrackerRow(tracker: tracker, discreet: store.journal.discreet)
                        }
                        .buttonStyle(.plain)
                        TrackerKeyStats(tracker: tracker)
                            .padding(.bottom, 15)
                    }
                }
                .padding(20)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("Progress")
    }
}

struct SettingsView: View {
    @Environment(JournalStore.self) private var store
    @State private var export: JournalDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var pendingImport: Journal?
    @State private var showingImportConfirmation = false
    @State private var authenticating = false
    let onLockEnabled: () -> Void

    var body: some View {
        Form {
            Section("Privacy") {
                Toggle("Discreet names", isOn: Binding(get: { store.journal.discreet }, set: { value in
                    _ = store.update { $0.discreet = value }
                }))
                Toggle("Lock with Face ID or passcode", isOn: Binding(get: { store.journal.locked }, set: { value in
                    Task { await setLock(value) }
                }))
                .disabled(authenticating)
            }
            if UIApplication.shared.supportsAlternateIcons {
                Section("Appearance") {
                    NavigationLink("App icon") { AppIconSettings() }
                }
            }
            Section("Notifications") {
                NavigationLink("Tracker reminders") { ReminderSettings() }
            }
            Section("Organization") {
                Picker("Tracker order", selection: Binding(get: { store.journal.order }, set: { value in
                    _ = store.update { $0.order = value }
                })) {
                    ForEach(TrackerOrder.allCases, id: \.self) { order in Text(order.title).tag(order) }
                }
                NavigationLink("Reorder trackers") { ReorderView() }
                NavigationLink("Archived trackers") { ArchiveView() }
            }
            Section("Local data") {
                Button("Export journal as JSON", systemImage: "square.and.arrow.up") {
                    do {
                        export = JournalDocument(data: try store.journal.encoded())
                        exporting = true
                    } catch { store.error = String(localized: "Unable to prepare the export.") }
                }
                Button("Import a JSON journal", systemImage: "square.and.arrow.down") { importing = true }
                Text("To keep a copy on this device, choose On My iPhone in Files.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .fileExporter(isPresented: $exporting, document: export, contentType: .json, defaultFilename: "Jalon") { result in
            if case .failure = result { store.error = String(localized: "Export failed.") }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                pendingImport = try Journal.decode(Data(contentsOf: url))
                showingImportConfirmation = true
            } catch {
                store.error = String(localized: "This file is not a valid Jalon journal.")
            }
        }
        .confirmationDialog("Replace the local journal?", isPresented: $showingImportConfirmation, titleVisibility: .visible) {
            Button("Replace", role: .destructive) {
                if let pendingImport { _ = store.replace(with: pendingImport) }
            }
        } message: {
            Text("Your trackers and their history will be replaced with the contents of the file.")
        }
    }

    private func setLock(_ value: Bool) async {
        authenticating = true
        defer { authenticating = false }
        do {
            guard try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: String(localized: "Change the Jalon lock settings")) else { return }
            if value { onLockEnabled() }
            _ = store.update { $0.locked = value }
        } catch {
            store.error = String(localized: "Unable to verify your identity on this iPhone.")
        }
    }
}

private struct JournalDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private struct ArchiveView: View {
    @Environment(JournalStore.self) private var store

    var body: some View {
        let archived = store.journal.trackers.filter(\.archived)
        List(archived) { tracker in
            NavigationLink(tracker.displayName(discreet: store.journal.discreet)) { TrackerDetail(id: tracker.id) }
        }
        .overlay {
            if archived.isEmpty { ContentUnavailableView("No archived trackers", systemImage: "archivebox") }
        }
        .navigationTitle("Archived trackers")
    }
}

private struct ReorderView: View {
    @Environment(JournalStore.self) private var store

    var body: some View {
        List {
            ForEach(store.journal.trackers.filter { !$0.archived }) { tracker in
                Label(tracker.displayName(discreet: store.journal.discreet),
                      systemImage: store.journal.discreet ? "circle.dashed" : tracker.icon)
            }
            .onMove { from, to in
                _ = store.update {
                    var active = $0.trackers.filter { !$0.archived }
                    active.move(fromOffsets: from, toOffset: to)
                    $0.trackers = active + $0.trackers.filter(\.archived)
                    $0.order = .manual
                }
            }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Custom order")
    }
}
