import SwiftUI

struct AppIconSettings: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var applied = Icon.current
    @State private var preview = Icon.current
    @State private var changing = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Card {
                    VStack(spacing: 7) {
                        iconImage(preview, size: 116)
                            .padding(.bottom, 8)
                        Text(preview.title).font(.title3.weight(.semibold))
                        Text(preview == applied ? String(localized: "Current icon") : String(localized: "Preview"))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("app-icon-preview")
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 144 : 94), spacing: 9)], spacing: 9) {
                    ForEach(Icon.allCases) { option in choice(option) }
                }
                if preview != applied {
                    Button("Apply icon", systemImage: "checkmark") {
                        Task { await apply() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(changing)
                }
            }
            .padding(20)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("App icon")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func choice(_ option: Icon) -> some View {
        Button {
            preview = option
        } label: {
            VStack(spacing: 9) {
                iconImage(option, size: 54)
                Text(option.title).font(.subheadline.weight(.medium))
                if option == applied {
                    Label("Current", systemImage: "checkmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                } else {
                    Text("Current").font(.caption2.weight(.semibold)).hidden()
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 7)
            .frame(maxWidth: .infinity)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(option == preview ? Palette.accent : .clear, lineWidth: 1.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(TrackerPressStyle())
        .disabled(changing)
        .accessibilityIdentifier("app-icon-choice-\(option.rawValue)")
        .accessibilityAddTraits(option == preview ? .isSelected : [])
    }

    private func iconImage(_ option: Icon, size: CGFloat) -> some View {
        Image("Preview\(option.rawValue)")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.23))
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.23).strokeBorder(.primary.opacity(0.08))
            }
            .accessibilityHidden(true)
    }

    private func apply() async {
        changing = true
        defer { changing = false }
        do {
            try await UIApplication.shared.setAlternateIconName(preview.alternateName)
            applied = .current
        } catch {
            store.error = String(localized: "Unable to change the Jalon icon.")
        }
    }

    private enum Icon: String, CaseIterable, Identifiable {
        case original = "AppIcon"
        case paper = "AppIconPaper"
        case graphite = "AppIconGraphite"

        var id: Self { self }
        var alternateName: String? { self == .original ? nil : rawValue }
        @MainActor static var current: Icon {
            UIApplication.shared.alternateIconName.flatMap(Icon.init(rawValue:)) ?? .original
        }

        var title: String {
            switch self {
            case .original: String(localized: "Original")
            case .paper: String(localized: "Paper")
            case .graphite: String(localized: "Graphite")
            }
        }
    }
}
