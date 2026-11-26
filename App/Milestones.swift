import SwiftUI

struct NextMilestoneCard: View {
    let tracker: Tracker
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let moment = TrackerInsights(tracker: tracker, now: context.date, calendar: calendar)
            let step = step(for: moment)
            let tint = Palette.tint(tracker.tint)
            VStack(alignment: .leading, spacing: 15) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(step.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(step.title)
                            .font(.title2.weight(.semibold))
                            .tracking(-0.65)
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: step.icon)
                        .font(.title3.weight(.medium))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 30, height: 32)
                        .accessibilityHidden(true)
                }
                if let progress = step.progress {
                    rail(progress, insights: moment)
                    .animation(reduceMotion || tracker.mode != .activity ? nil : .easeOut(duration: Catalog.bundled.motion.fillDuration), value: progress)
                    .accessibilityHidden(true)
                }
                Text(step.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                let count = moment.achievementCount
                if let earned = moment.achievementThresholds.last(where: { $0 <= count }) {
                    Divider()
                    Label(moment.achievementTitle(earned), systemImage: "checkmark.seal")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.accent)
                        .accessibilityLabel("Milestone reached: \(moment.achievementTitle(earned))")
                }
            }
            .padding(18)
            .background {
                RoundedRectangle(cornerRadius: 24)
                    .fill(Palette.surface)
                    .overlay {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(.linearGradient(colors: [tint.opacity(0.21), tint.opacity(0.03)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
            }
            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(tint.opacity(0.29)) }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("tracker-next-milestone")
        }
    }

    private func rail(_ progress: Double, insights: TrackerInsights) -> some View {
        let segments = switch tracker.mode {
        case .activity: tracker.weeklyTarget <= 12 ? tracker.weeklyTarget : 0
        case .elapsed: insights.typicalInterval == nil ? 2 : 0
        case .abstinence: 0
        }
        return Group {
            if segments > 0 {
                HStack(spacing: 4) {
                    ForEach(1...segments, id: \.self) { index in
                        Capsule().fill(index <= Int((progress * Double(segments)).rounded())
                                       ? Palette.accent : Palette.accent.opacity(0.13))
                    }
                }
            } else {
                GeometryReader { geometry in
                    let width = geometry.size.width
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.accent.opacity(0.13))
                        Capsule().fill(Palette.accent.gradient).frame(width: width * min(1, max(0, progress)))
                        if let target = insights.nextAbstinenceTarget {
                            let earlier = insights.achievementThresholds.filter { $0 < target.days }
                            ForEach(earlier, id: \.self) { day in
                                Circle()
                                    .fill(Palette.surface)
                                    .frame(width: 3, height: 3)
                                    .offset(x: max(0, width * Double(day) / Double(target.days) - 1.5))
                            }
                        }
                    }
                }
            }
        }
        .frame(height: 5)
    }

    private struct Step {
        let label: String
        let title: String
        let detail: String
        let icon: String
        let progress: Double?
    }

    private func step(for insights: TrackerInsights) -> Step {
        switch tracker.mode {
        case .abstinence:
            guard let next = insights.nextAbstinenceTarget else {
                return Step(label: String(localized: "Milestones reached"), title: String(localized: "A streak at your own pace"),
                            detail: String(localized: "You reached the last milestone. Find your full journey in Progress."),
                            icon: "checkmark.seal", progress: 1)
            }
            let duration = next.remaining < 60 ? String(localized: "Less than a minute") : DurationLabel.text(next.remaining)
            return Step(
                label: insights.achievementCount >= next.days ? String(localized: "Milestone to reach again") : String(localized: "Next milestone"),
                title: insights.achievementTitle(next.days),
                detail: String(localized: "\(duration) until this milestone."),
                icon: "flag", progress: next.progress
            )
        case .activity:
            let remaining = max(0, tracker.weeklyTarget - insights.weekCount)
            if remaining == 0 {
                let detail = insights.weekEnd.map {
                    String(localized: "Next week starts \($0.formatted(.dateTime.day().month(.wide))).")
                } ?? String(localized: "You reached your goal for this week.")
                return Step(label: String(localized: "This week’s goal"), title: String(localized: "Goal reached"), detail: detail,
                            icon: "checkmark.seal", progress: 1)
            }
            return Step(label: String(localized: "This week’s goal"),
                        title: String(localized: "\(remaining) more sessions"),
                        detail: remaining == 1 ? String(localized: "One more session to reach this week’s goal.") : String(localized: "Every session counts toward your weekly goal."),
                        icon: "flag", progress: Double(insights.weekCount) / Double(tracker.weeklyTarget))
        case .elapsed:
            guard let interval = insights.typicalInterval else {
                return Step(label: String(localized: "Your rhythm"), title: String(localized: "A pattern is emerging"),
                            detail: String(localized: "\(insights.distinctIntervals) / 2 intervals recorded to estimate your rhythm."),
                            icon: "clock.arrow.circlepath",
                            progress: Double(insights.distinctIntervals) / 2)
            }
            let reference = tracker.lastDate.addingTimeInterval(interval)
            let day = Date.FormatStyle.dateTime.day().month(.wide)
            let formatted = reference.formatted(interval < 86_400 ? day.hour().minute() : day)
            let progress = tracker.elapsed(at: insights.now) / interval
            return Step(label: String(localized: "Estimated date"),
                        title: progress >= 1 ? String(localized: "Estimated date reached") : String(localized: "Around \(formatted)"),
                        detail: String(localized: "Typical interval · \(DurationLabel.text(interval))"),
                        icon: "calendar", progress: progress)
        }
    }
}

struct Milestones: View {
    let tracker: Tracker
    @Environment(\.calendar) private var calendar

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let insights = TrackerInsights(tracker: tracker, now: context.date, calendar: calendar)
            let count = insights.achievementCount
            let reached = insights.achievementThresholds.filter { $0 <= count }
            let next = insights.achievementThresholds.first { $0 > count }
            VStack(alignment: .leading, spacing: 10) {
                Text("Milestones").font(.title3.bold())
                Card {
                    VStack(alignment: .leading, spacing: 13) {
                        ForEach(reached.reversed(), id: \.self) { threshold in
                            achievement(insights.achievementTitle(threshold), reached: true)
                        }
                        if let next {
                            if !reached.isEmpty { Divider() }
                            achievement(insights.achievementTitle(next), reached: false)
                        }
                    }
                }
            }
        }
    }

    private func achievement(_ title: String, reached: Bool) -> some View {
        HStack(spacing: 11) {
            Image(systemName: reached ? "checkmark.seal.fill" : "flag")
                .foregroundStyle(reached ? Palette.accent : .secondary)
                .frame(width: 23)
                .accessibilityHidden(true)
            Text(title).font(.subheadline.weight(.medium))
            Spacer(minLength: 8)
            Text(reached ? String(localized: "Reached") : String(localized: "Upcoming")).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
