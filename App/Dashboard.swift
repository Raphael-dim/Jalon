import SwiftUI

struct Dashboard: View {
    @Environment(JournalStore.self) private var store
    @State private var adding = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Jalon")
                    .font(.largeTitle.weight(.semibold))
                    .tracking(-1.6)
                    .accessibilityAddTraits(.isHeader)
                if store.active.isEmpty {
                    empty
                } else {
                    VStack(spacing: 12) {
                        ForEach(store.active) { tracker in
                            NavigationLink(value: tracker.id) {
                                TrackerRow(tracker: tracker, discreet: store.journal.discreet)
                            }
                            .buttonStyle(TrackerPressStyle())
                        }
                    }
                }
                Button { adding = true } label: {
                    Label("New tracker", systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 28)
            .frame(maxWidth: 580)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $adding) { PresetPicker() }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 28).fill(.white.opacity(0.06))
                    .frame(width: 102, height: 102).rotationEffect(.degrees(-12))
                Image(systemName: "flag.checkered.2.crossed")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(Palette.mist)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .accessibilityHidden(true)
            Text("Your first tracker").font(.title.bold())
            Text("Choose a habit to quit, an activity to repeat, or a date to remember.")
                .foregroundStyle(.white.opacity(0.77))
        }
        .padding(26)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
        .background(Palette.ink.gradient, in: RoundedRectangle(cornerRadius: 30))
    }
}

struct TrackerRow: View {
    let tracker: Tracker
    var discreet = false
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 112
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let count = tracker.weekCount(at: context.date)
            let activity = tracker.mode == .activity
            HStack(spacing: 14) {
                TrackerGlyph(icon: discreet ? "circle.dashed" : tracker.icon,
                             tint: Palette.tint(tracker.tint), motion: tracker.glyphMotion)
                VStack(alignment: .leading, spacing: 4) {
                    Text(tracker.displayName(discreet: discreet)).font(.headline).lineLimit(1)
                    Text(activity ? String(localized: "\(count) / \(tracker.weeklyTarget)") : DurationLabel.text(tracker.elapsed(at: context.date)))
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .contentTransition(.numericText())
                        .animation(activity && !reduceMotion ? .easeOut(duration: Catalog.bundled.motion.fillDuration) : nil, value: count)
                    Text(summaryLabel)
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary).accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .leading)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 23))
            .contentShape(RoundedRectangle(cornerRadius: 23))
            .accessibilityElement(children: .combine)
        }
    }

    private var summaryLabel: LocalizedStringKey {
        switch tracker.mode {
        case .activity: "Sessions this week"
        case .abstinence: "Time without a slip"
        case .elapsed: "Time since the event"
        }
    }
}
