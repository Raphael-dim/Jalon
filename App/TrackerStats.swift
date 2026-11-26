import Charts
import SwiftUI

struct TrackerKeyStats: View {
    let tracker: Tracker
    var snapshotDate: Date?
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let snapshotDate {
            statCards(at: snapshotDate)
        } else {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                statCards(at: context.date)
            }
        }
    }

    private func statCards(at date: Date) -> some View {
        let insights = TrackerInsights(tracker: tracker, now: date, calendar: calendar)
        let values = metrics(insights)
        let stacked = typeSize.isAccessibilitySize || (values.count == 3 && typeSize >= .xxLarge)
        let compact = !stacked && values.count == 3
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            ForEach(values) { value in
                Card(padding: compact ? 12 : 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(value.amount)
                            .font(.title3.weight(.semibold).monospacedDigit())
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        let title = Text(value.title).font(.caption).foregroundStyle(.secondary)
                        if compact {
                            title.lineLimit(2, reservesSpace: true)
                        } else {
                            title
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("tracker-key-stats")
    }

    private func metrics(_ insights: TrackerInsights) -> [StatValue] {
        switch tracker.mode {
        case .abstinence:
            [
                StatValue(String(localized: "Longest streak"), DurationLabel.text(tracker.best(at: insights.now))),
                StatValue(String(localized: "Average streak"), insights.averageInterval.map(DurationLabel.text) ?? "—"),
                StatValue(String(localized: "Slips in 30 days"), insights.entriesInLast30Days.formatted())
            ]
        case .activity:
            [
                StatValue(String(localized: "Total sessions"), insights.total.formatted()),
                StatValue(String(localized: "Weekly average"), insights.weeklyAverage.map {
                    $0.formatted(.number.precision(.fractionLength(0...1)))
                } ?? "—"),
                StatValue(String(localized: "Best week"), insights.bestWeek.formatted())
            ]
        case .elapsed:
            [
                StatValue(String(localized: "Events recorded"), insights.total.formatted()),
                StatValue(String(localized: "Average interval"), insights.averageInterval.map(DurationLabel.text) ?? "—")
            ]
        }
    }
}

struct TrackerStats: View {
    let tracker: Tracker
    @Environment(\.calendar) private var calendar

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let insights = TrackerInsights(tracker: tracker, now: context.date, calendar: calendar)
            VStack(alignment: .leading, spacing: 12) {
                Text("Trend").font(.title3.bold())
                if insights.total > 0 {
                    chart(insights)
                } else {
                    Card { Text("The chart appears after your first entry.").foregroundStyle(.secondary) }
                }
                Text("In detail").font(.title3.bold()).padding(.top, 4)
                Card {
                    VStack(spacing: 0) {
                        let values = details(insights)
                        ForEach(values) { value in
                            if value.id != values.first?.id { Divider() }
                            statRow(value)
                        }
                    }
                }
            }
        }
    }

    private func chart(_ insights: TrackerInsights) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Last 8 weeks").font(.subheadline.weight(.semibold))
                Chart {
                    ForEach(insights.weeks, id: \.date) { week in
                        BarMark(x: .value(String(localized: "Week"), week.date, unit: .weekOfYear),
                                y: .value(String(localized: "Entries"), week.count))
                            .foregroundStyle(Palette.accent.gradient)
                            .cornerRadius(4)
                    }
                    if tracker.mode == .activity {
                        RuleMark(y: .value(String(localized: "Weekly goal"), tracker.weeklyTarget))
                            .foregroundStyle(.secondary)
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    }
                }
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                .frame(height: 136)
                if tracker.mode == .activity {
                    Text("The line marks your current weekly goal.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func details(_ insights: TrackerInsights) -> [StatValue] {
        let intervals = insights.intervalSamples
        var values: [StatValue]
        switch tracker.mode {
        case .abstinence:
            let remaining = insights.remainingToRecord
            values = [
                StatValue(String(localized: "Total slips"), insights.total.formatted()),
                StatValue(String(localized: "Time to match your record"),
                          remaining > 0 ? DurationLabel.text(remaining) : String(localized: "Record reached"))
            ]
        case .activity:
            let completed = insights.finishedWeeks.count { $0.count >= tracker.weeklyTarget }
            values = [
                StatValue(String(localized: "Sessions in 30 days"), insights.entriesInLast30Days.formatted()),
                StatValue(String(localized: "Weeks meeting the goal · 8 weeks"),
                          insights.finishedWeeks.isEmpty ? "—" : String(localized: "\(completed) / \(insights.finishedWeeks.count)"))
            ]
        case .elapsed:
            values = [
                StatValue(String(localized: "Events in 30 days"), insights.entriesInLast30Days.formatted()),
                StatValue(String(localized: "Typical interval (median)"), duration(insights.typicalInterval)),
                StatValue(String(localized: "Shortest interval"), duration(intervals.min())),
                StatValue(String(localized: "Longest interval"), duration(intervals.max()))
            ]
        }
        let amounts = insights.quantities
        if !amounts.isEmpty, let unit = tracker.prompts.first(where: { $0.kind == .quantity })?.unit {
            let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))
            let total = amounts.reduce(0, +)
            values.append(StatValue(String(localized: "Total amount recorded"), String(localized: "\(total.formatted(format)) \(unit)")))
            values.append(StatValue(String(localized: "Average amount recorded"), String(localized: "\((total / Double(amounts.count)).formatted(format)) \(unit)")))
        }
        return values
    }

    private func duration(_ value: TimeInterval?) -> String { value.map(DurationLabel.text) ?? "—" }

    private func statRow(_ value: StatValue) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                Text(value.title).fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                amount(value)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(value.title)
                amount(value)
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private func amount(_ value: StatValue) -> some View {
        Text(value.amount).font(.subheadline.weight(.semibold).monospacedDigit())
    }
}

private struct StatValue: Identifiable {
    let title: String
    let amount: String
    var id: String { title }

    init(_ title: String, _ amount: String) {
        self.title = title
        self.amount = amount
    }
}
