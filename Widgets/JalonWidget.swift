import AppIntents
import SwiftUI
import WidgetKit

struct WidgetTracker: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Tracker")
    static let defaultQuery = WidgetTrackerQuery()
    var id: UUID
    var title: String
    var icon: String
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", image: .init(systemName: icon))
    }

    init(_ item: WidgetSnapshot.Item) {
        id = item.id
        title = item.title
        icon = item.icon
    }
}

struct WidgetTrackerQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [WidgetTracker] {
        WidgetSnapshot.read().items.filter { identifiers.contains($0.id) }.map(WidgetTracker.init)
    }

    func suggestedEntities() async throws -> [WidgetTracker] {
        WidgetSnapshot.read().items.map(WidgetTracker.init)
    }
}

struct WidgetSelection: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Choose a tracker"
    @Parameter(title: "Tracker") var tracker: WidgetTracker?
}

struct JalonTimeline: TimelineEntry {
    var date: Date
    var item: WidgetSnapshot.Item?
}

struct JalonProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> JalonTimeline {
        JalonTimeline(date: .now, item: .init(id: UUID(), title: String(localized: "My tracker"), icon: "flag",
                                             lastDate: .now.addingTimeInterval(-259_200), target: nil, weekDates: []))
    }

    func snapshot(for configuration: WidgetSelection, in context: Context) async -> JalonTimeline {
        if context.isPreview { return placeholder(in: context) }
        return entry(configuration)
    }

    func timeline(for configuration: WidgetSelection, in context: Context) async -> Timeline<JalonTimeline> {
        let current = entry(configuration)
        let nextWeek = Calendar.current.dateInterval(of: .weekOfYear, for: current.date)?.end
        return Timeline(entries: [current], policy: .after(nextWeek ?? current.date.addingTimeInterval(3600)))
    }

    private func entry(_ configuration: WidgetSelection) -> JalonTimeline {
        let all = WidgetSnapshot.read().items
        let selected = configuration.tracker.map { chosen in all.first { $0.id == chosen.id } } ?? all.first
        return JalonTimeline(date: .now, item: selected)
    }
}

struct WidgetContent: View {
    @Environment(\.widgetFamily) private var family
    var entry: JalonTimeline

    var body: some View {
        Group {
            if let item = entry.item {
                VStack(alignment: .leading, spacing: 6) {
                    Label(item.title, systemImage: item.icon)
                        .font(.caption.weight(.semibold)).lineLimit(1)
                    if let target = item.target {
                        Text("\(item.progress(at: entry.date)) / \(target)")
                            .font(.title2.bold().monospacedDigit())
                        if family != .accessoryRectangular {
                            Text("This week").font(.caption).foregroundStyle(.secondary)
                        }
                    } else {
                        Text(item.lastDate, style: .timer)
                            .font(.title2.bold().monospacedDigit()).lineLimit(1).minimumScaleFactor(0.65)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .privacySensitive()
                .widgetURL(item.url)
            } else {
                Label("Open Jalon", systemImage: "chart.line.uptrend.xyaxis").font(.headline)
            }
        }
        .containerBackground(for: .widget) {
            Color(red: 0.09, green: 0.12, blue: 0.20)
        }
        .foregroundStyle(.white)
    }
}

@main
struct JalonWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "JalonProgress", intent: WidgetSelection.self, provider: JalonProvider()) {
            WidgetContent(entry: $0)
        }
        .configurationDisplayName("Jalon Progress")
        .description("See your elapsed time or weekly goal at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
