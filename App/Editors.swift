import SwiftUI

struct PresetPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var mode = TrackingMode.abstinence
    @State private var draft: Tracker?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    Picker("Category", selection: $mode) {
                        Text("Habits").tag(TrackingMode.abstinence)
                        Text("Goals").tag(TrackingMode.activity)
                        Text("Events").tag(TrackingMode.elapsed)
                    }
                    .pickerStyle(.segmented)
                    Button("Create a custom tracker", systemImage: "plus") {
                        draft = Tracker(name: "", mode: mode, icon: "circle.dashed", tint: "violet", start: .now)
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                    ForEach(presets.filter { $0.category == nil }) { preset in
                        presetRow(preset)
                    }
                    ForEach(Preset.Category.allCases) { category in
                        let options = presets.filter { $0.category == category }
                        if !options.isEmpty {
                            Text(category.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.top, 7)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(options) { preset in
                                presetRow(preset)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(Palette.paper)
            .navigationTitle("New tracker")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .navigationDestination(item: $draft) { tracker in
                TrackerEditor(tracker: tracker, isNew: true) { dismiss() }
            }
        }
    }

    private var presets: [Preset] { Catalog.bundled.presets.filter { $0.mode == mode } }

    private func presetRow(_ preset: Preset) -> some View {
        Button {
            draft = Tracker(name: preset.localizedName, mode: preset.mode, icon: preset.icon,
                            tint: preset.tint, start: .now, weeklyTarget: preset.weeklyTarget ?? 3,
                            prompts: preset.localizedPrompts)
        } label: {
            Card(padding: 12) {
                HStack(spacing: 12) {
                    TrackerGlyph(icon: preset.icon, tint: Palette.tint(preset.tint))
                    Text(preset.localizedName).font(.headline)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(TrackerPressStyle())
    }
}

struct TrackerEditor: View {
    @Environment(JournalStore.self) private var store
    @State var tracker: Tracker
    let isNew: Bool
    let onSave: () -> Void

    var body: some View {
        Form {
            Section("Tracker") {
                TextField("Name", text: $tracker.name)
                DatePicker(tracker.mode == .activity ? String(localized: "Tracking start") : String(localized: "Starting point"),
                           selection: $tracker.start, in: ...latestStart)
                if tracker.mode == .activity {
                    Stepper("\(tracker.weeklyTarget) sessions per week", value: $tracker.weeklyTarget, in: 1...99)
                }
            }
            Section("Appearance") {
                ScrollView(.horizontal) {
                    HStack(spacing: 14) {
                        ForEach(Array(Set(Palette.icons + [tracker.icon])).sorted(), id: \.self) { icon in
                            Button {
                                tracker.icon = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.title3)
                                    .frame(width: 38, height: 42)
                                    .foregroundStyle(tracker.icon == icon ? Palette.accent : .primary)
                                    .overlay(alignment: .bottom) {
                                        if tracker.icon == icon {
                                            Capsule().fill(Palette.accent).frame(width: 10, height: 2)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(Image(systemName: icon)))
                            .accessibilityAddTraits(tracker.icon == icon ? .isSelected : [])
                        }
                    }.padding(.vertical, 5)
                }
                .scrollIndicators(.hidden)
                HStack(spacing: 15) {
                    ForEach(Palette.tints, id: \.self) { tint in
                        Button { tracker.tint = tint } label: {
                            Circle().fill(Palette.tint(tint)).frame(width: 34, height: 34)
                                .overlay { if tracker.tint == tint { Image(systemName: "checkmark").foregroundStyle(Palette.ink) } }
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(colorName(tint))
                        .accessibilityAddTraits(tracker.tint == tint ? .isSelected : [])
                    }
                }
            }
        }
        .navigationTitle(isNew ? String(localized: "Set up tracker") : String(localized: "Edit tracker"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(isNew ? String(localized: "Create") : String(localized: "Save")) {
                    tracker.name = tracker.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if store.save(tracker) { onSave() }
                }
                .disabled(tracker.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var latestStart: Date { min(Date.now, tracker.entries.map(\.date).min() ?? .now) }

    private func colorName(_ tint: String) -> String {
        switch tint {
        case "blue": String(localized: "Blue")
        case "mint": String(localized: "Mint")
        case "orange": String(localized: "Orange")
        case "rose": String(localized: "Pink")
        default: String(localized: "Purple")
        }
    }
}

struct EntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(JournalStore.self) private var store
    @State private var entry: Entry
    @State private var amount: String
    @State private var showNote: Bool
    @State private var deleting = false
    @FocusState private var quantityFocused: Bool
    let tracker: Tracker
    let editing: Bool

    init(tracker: Tracker, entry: Entry? = nil) {
        self.tracker = tracker
        editing = entry != nil
        _entry = State(initialValue: entry ?? Entry())
        _amount = State(initialValue: entry?.quantity?.formatted(.number.grouping(.never)) ?? "")
        _showNote = State(initialValue: !(entry?.note.isEmpty ?? true))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    Card {
                        DatePicker("Date and time", selection: $entry.date, in: tracker.start...max(Date.now, tracker.start))
                            .accessibilityIdentifier("entry-timestamp")
                    }
                    ForEach(Array(tracker.prompts.enumerated()), id: \.offset) { _, prompt in
                        Card {
                            VStack(alignment: .leading, spacing: 13) {
                                Text(prompt.title).font(.headline)
                                switch prompt.kind {
                                case .choice: choices(prompt.choices ?? [])
                                case .quantity: quantity(prompt)
                                }
                            }
                        }
                    }
                    if showNote {
                        Card { TextField("Optional note", text: $entry.note, axis: .vertical).lineLimit(3...6) }
                    } else {
                        Button("Add a note", systemImage: "text.badge.plus") { showNote = true }
                            .padding(.horizontal, 4)
                    }
                    if editing {
                        Button("Delete entry", systemImage: "trash", role: .destructive) { deleting = true }
                            .padding(.vertical, 10)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle(editing ? String(localized: "Edit entry") : tracker.mode.action)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(!validAmount)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { quantityFocused = false }
                }
            }
            .confirmationDialog("Delete this entry?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    var copy = tracker
                    copy.entries.removeAll { $0.id == entry.id }
                    if store.save(copy) { dismiss() }
                }
            }
        }
    }

    private var parsedAmount: Double? {
        try? Double(amount, format: .number, lenient: false)
    }

    private var validAmount: Bool {
        amount.isEmpty || (parsedAmount.map { $0.isFinite && $0 > 0 } ?? false)
    }

    private func save() {
        guard validAmount else { return }
        var copy = tracker
        entry.quantity = parsedAmount
        copy.entries.removeAll { $0.id == entry.id }
        copy.entries.append(entry)
        if store.save(copy) { dismiss() }
    }

    private func choices(_ choices: [Prompt.Choice]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))], spacing: 8) {
            ForEach(choices) { choice in
                let selected = entry.choice == choice
                Button {
                    let motion = Catalog.bundled.motion
                    withAnimation(reduceMotion ? nil : .spring(response: motion.response, dampingFraction: motion.damping)) {
                        entry.choice = selected ? nil : choice
                    }
                } label: {
                    VStack(spacing: 7) {
                        Image(systemName: choice.icon).font(.title2)
                            .symbolEffect(.bounce, value: selected && !reduceMotion)
                            .accessibilityHidden(true)
                        Text(choice.title).font(.caption.weight(.semibold)).multilineTextAlignment(.center)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, minHeight: 70)
                    .foregroundStyle(selected ? Palette.accent : .primary)
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(selected ? Palette.accent : .secondary.opacity(0.2), lineWidth: selected ? 1.5 : 1)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: entry.choice)
    }

    private func quantity(_ prompt: Prompt) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Optional", text: $amount)
                    .keyboardType(.decimalPad).focused($quantityFocused)
                Text(prompt.unit ?? "").foregroundStyle(.secondary)
                Button("Decrease", systemImage: "minus.circle") { changeAmount(by: -1) }
                    .labelStyle(.iconOnly).font(.title2).frame(minWidth: 44, minHeight: 44)
                Button("Increase", systemImage: "plus.circle.fill") { changeAmount(by: 1) }
                    .labelStyle(.iconOnly).font(.title2).frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.borderless)
            if prompt.showsDrinkCount, let number = parsedAmount, number.isFinite, number > 0 {
                let visible = Int(min(8, ceil(number)))
                HStack(spacing: 6) {
                    ForEach(0..<visible, id: \.self) { _ in
                        Image(systemName: entry.choice?.icon ?? "wineglass")
                    }
                    if number > 8 { Text(verbatim: "+").font(.caption.bold()) }
                }
                .font(.body.weight(.semibold)).foregroundStyle(Palette.accent)
                .animation(reduceMotion ? nil : .easeOut(duration: Catalog.bundled.motion.fillDuration), value: visible)
                .accessibilityHidden(true)
            }
            if !validAmount {
                Text("Enter an amount greater than zero.").font(.caption).foregroundStyle(.red)
            }
        }
    }

    private func changeAmount(by delta: Double) {
        let value = max(0, (parsedAmount ?? 0) + delta)
        amount = value == 0 ? "" : value.formatted(.number.grouping(.never))
    }
}
