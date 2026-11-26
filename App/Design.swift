import SwiftUI

enum Palette {
    static let ink = Color(red: 0.08, green: 0.11, blue: 0.18)
    static let paper = Color(light: UIColor(red: 0.96, green: 0.96, blue: 0.94, alpha: 1), dark: UIColor(red: 0.06, green: 0.08, blue: 0.13, alpha: 1))
    static let surface = Color(light: .white, dark: UIColor(red: 0.11, green: 0.14, blue: 0.21, alpha: 1))
    static let accent = Color(light: UIColor(red: 0.22, green: 0.26, blue: 0.72, alpha: 1), dark: UIColor(red: 0.68, green: 0.71, blue: 1, alpha: 1))
    static let mist = Color(red: 0.74, green: 0.77, blue: 1)
    static let tints = ["violet", "blue", "mint", "orange", "rose"]
    static let icons = ["circle.dashed", "bolt", "heart", "star", "leaf", "flame", "clock", "figure.run", "dumbbell", "book", "wineglass", "smoke", "wind", "suit.club", "gamecontroller", "bag", "rectangle.stack", "eye.slash", "figure.mind.and.body"]

    static func tint(_ name: String) -> Color {
        switch name {
        case "blue": Color(red: 0.49, green: 0.74, blue: 1)
        case "mint": Color(red: 0.47, green: 0.82, blue: 0.69)
        case "orange": Color(red: 1, green: 0.69, blue: 0.43)
        case "rose": Color(red: 0.99, green: 0.66, blue: 0.75)
        default: mist
        }
    }
}

private extension Color {
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

struct TrackerGlyph: View {
    let icon: String
    let tint: Color
    var motion: Motion?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 23
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 42

    struct Motion {
        let mode: TrackingMode
        let revision: Int
    }

    private var animatedRevision: Int { reduceMotion ? 0 : motion?.revision ?? 0 }

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size, weight: .medium))
            .symbolEffect(.bounce.up, options: .nonRepeating, value: motion?.mode == .activity ? animatedRevision : 0)
            .symbolEffect(.pulse, options: .nonRepeating, value: motion?.mode == .activity ? 0 : animatedRevision)
            .symbolRenderingMode(.monochrome)
            .frame(width: max(38, size + 10), height: height)
            .overlay(alignment: .bottom) {
                Capsule()
                    .fill(tint)
                    .frame(width: 9, height: 2)
            }
            .accessibilityHidden(true)
    }
}

extension Tracker {
    var glyphMotion: TrackerGlyph.Motion { .init(mode: mode, revision: entries.count) }
}

struct TrackerPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let motion = Catalog.bundled.motion
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? motion.pressScale : 1)
            .animation(reduceMotion ? nil : .spring(response: motion.response, dampingFraction: motion.damping),
                       value: configuration.isPressed)
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 24))
    }
}

enum DurationLabel {
    static func text(_ interval: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.zeroFormattingBehavior = .dropLeading
        switch interval {
        case 86_400...: formatter.allowedUnits = [.day, .hour]
        case 3_600...: formatter.allowedUnits = [.hour, .minute]
        case 60...: formatter.allowedUnits = [.minute]
        default: formatter.allowedUnits = [.second]
        }
        return formatter.string(from: interval.rounded(.down)) ?? ""
    }
}
