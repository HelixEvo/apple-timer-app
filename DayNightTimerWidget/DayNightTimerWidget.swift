import SwiftUI
import WidgetKit

private struct HourglassEntry: TimelineEntry {
    let date: Date
    let day: DateInterval
    let phase: DayPhase
    let progress: Double

    init(date: Date, phase: DayPhase, calendar: Calendar) {
        self.date = date
        day = DayCycle.dayInterval(at: date, calendar: calendar)
        self.phase = phase
        progress = DayCycle.dayProgress(at: date, calendar: calendar)
    }
}

private struct HourglassTimeline: TimelineProvider {
    func placeholder(in context: Context) -> HourglassEntry {
        let now = Date.now
        let calendar = Calendar.current
        let phase = DayCycle.phase(at: now, settings: TimerSettings.load(), calendar: calendar)
        return HourglassEntry(date: now, phase: phase, calendar: calendar)
    }

    func getSnapshot(in context: Context, completion: @escaping (HourglassEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HourglassEntry>) -> Void) {
        let now = Date.now
        let settings = TimerSettings.load()
        let calendar = Calendar.current
        let horizon = now.addingTimeInterval(30 * 3600)
        var cursor = now
        var entries: [HourglassEntry] = []

        var phase = DayCycle.phase(at: now, settings: settings, calendar: calendar)
        while cursor <= horizon {
            if let transition = phase.end, transition <= cursor {
                phase = DayCycle.phase(at: cursor, settings: settings, calendar: calendar)
            }
            let entry = HourglassEntry(date: cursor, phase: phase, calendar: calendar)
            entries.append(entry)

            // Midnight resets the sand. Sunrise and sunset only change its colour.
            var boundary = entry.day.end
            if let transition = entry.phase.end, transition > cursor {
                boundary = min(boundary, transition)
            }
            let nextSample = cursor.addingTimeInterval(15 * 60)
            // Coalesce a regular snapshot with a transition less than five minutes later.
            cursor = boundary > cursor && boundary <= nextSample.addingTimeInterval(300)
                ? boundary
                : nextSample
        }

        // The remaining entries still cover the next morning if iPadOS delays a reload.
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(18 * 3600))))
    }
}

private struct HourglassWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    let entry: HourglassEntry

    private var showsSky: Bool {
        renderingMode == .fullColor && showsBackground
    }

    private var ink: Color {
        guard showsSky else { return .primary }
        return entry.phase.isDay ? Color(red: 0.03, green: 0.10, blue: 0.19) : .white
    }

    private var secondaryInk: Color {
        guard showsSky else { return .secondary }
        return entry.phase.isDay
            ? Color(red: 0.07, green: 0.18, blue: 0.28)
            : Color(red: 0.82, green: 0.87, blue: 0.96)
    }

    private var accent: Color {
        guard showsSky else { return .primary }
        return entry.phase.isDay
            ? Color(red: 0.07, green: 0.20, blue: 0.33)
            : Color(red: 0.79, green: 0.88, blue: 1.00)
    }

    var body: some View {
        Group {
            if family == .systemSmall {
                small
            } else {
                medium
            }
        }
        .foregroundStyle(ink)
        .containerBackground(for: .widget) {
            if showsSky {
                PhaseSky(isDay: entry.phase.isDay, placement: .widget)
            }
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 3) {
            phaseLabel
            HStack(spacing: 2) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.progress, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                        .font(.system(size: 29, weight: .medium, design: .rounded))
                        .monospacedDigit()
                    Text("of day elapsed")
                        .font(.caption2)
                        .foregroundStyle(secondaryInk)
                }
                .minimumScaleFactor(0.75)
                .accessibilityElement(children: .combine)
                glass
                    .padding(.top, showsSky ? 12 : 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            nextTransition
                .font(.caption2.weight(.medium))
                .foregroundStyle(accent)
        }
    }

    private var medium: some View {
        GeometryReader { geometry in
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    phaseLabel
                    Spacer(minLength: 3)
                    Text(timerInterval: entry.day.start...entry.day.end, countsDown: true)
                        .font(.system(size: 32, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.65)
                        .lineLimit(1)
                    Text("until midnight")
                        .font(.caption)
                        .foregroundStyle(secondaryInk)
                    Spacer(minLength: 4)
                    nextTransition
                        .font(.caption.weight(.medium))
                        .foregroundStyle(accent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                glass
                    .padding(.top, showsSky ? geometry.size.height * 0.28 : 0)
                    .frame(width: geometry.size.width * 0.35)
            }
        }
    }

    private var phaseLabel: some View {
        Label {
            Text(entry.phase.isDay ? "Daytime" : "Nighttime")
                .font(.headline)
        } icon: {
            Image(systemName: entry.phase.isDay ? "sun.max.fill" : "moon.stars.fill")
                .font(.subheadline)
                .foregroundStyle(accent)
                .widgetAccentable()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var glass: some View {
        HourglassView(progress: entry.progress, isDay: entry.phase.isDay, animated: false)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
    }

    private var nextTransition: some View {
        Group {
            if let end = entry.phase.end {
                if end.timeIntervalSince(entry.date) > 24 * 3600 {
                    if entry.phase.isDay {
                        Text("Night on \(end, format: .dateTime.day().month(.abbreviated))")
                    } else {
                        Text("Day on \(end, format: .dateTime.day().month(.abbreviated))")
                    }
                } else if entry.phase.isDay {
                    Text("Night at \(end, style: .time)")
                } else {
                    Text("Day at \(end, style: .time)")
                }
            } else {
                Text(entry.phase.isDay ? "Daylight continues" : "Night continues")
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

@main
struct DayNightTimerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DayNightTimerWidget", provider: HourglassTimeline()) { entry in
            HourglassWidgetView(entry: entry)
        }
        .configurationDisplayName("Day & Night Timer")
        .description("Watch the day fill the hourglass and see when the light changes.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
