import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Binding var settings: TimerSettings
    @State private var showSettings = false
    @State private var lighting = LightingCache()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tick in
            let date = tick.date
            let calendar = Calendar.current
            let phase = lighting.phase(at: date, settings: settings, calendar: calendar)
            let day = DayCycle.dayInterval(at: date, calendar: calendar)
            let progress = DayCycle.dayProgress(at: date, calendar: calendar)
            DayDisplay(date: date, day: day, phase: phase, progress: progress,
                       usesSun: settings.mode == .sun && settings.latitude != nil && settings.longitude != nil,
                       animateGlass: scenePhase == .active && !showSettings,
                       openSettings: { showSettings = true })
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSettings) { SettingsView(settings: $settings) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                settings = TimerSettings.load()
                lighting = LightingCache()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            lighting = LightingCache()
        }
    }
}

// A solar phase can last months near a pole. Keep astronomical work off the animation clock.
private final class LightingCache {
    private var last: (at: Date, settings: TimerSettings, zone: TimeZone, phase: DayPhase)?

    func phase(at date: Date, settings: TimerSettings, calendar: Calendar) -> DayPhase {
        if let last, last.settings == settings, last.zone == calendar.timeZone,
           date >= last.at, date.timeIntervalSince(last.at) < 3600,
           last.phase.end.map({ date < $0 }) ?? true {
            return last.phase
        }
        let current = DayCycle.phase(at: date, settings: settings, calendar: calendar)
        last = (date, settings, calendar.timeZone, current)
        return current
    }
}

private struct DayDisplay: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let date: Date
    let day: DateInterval
    let phase: DayPhase
    let progress: Double
    let usesSun: Bool
    let animateGlass: Bool
    let openSettings: () -> Void

    private var tint: Color {
        phase.isDay ? Color(red: 1.0, green: 0.78, blue: 0.48) : Color(red: 0.63, green: 0.83, blue: 1.0)
    }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 740 && proxy.size.width > proxy.size.height * 1.08 && !typeSize.isAccessibilitySize
            let inset: CGFloat = proxy.size.width >= 680 ? 38 : 20
            let contentWidth = min(1160, max(1, proxy.size.width - 2 * inset))
            let instrumentSize = wide
                ? min(contentWidth * 0.50, max(230, proxy.size.height - 150))
                : min(contentWidth, min(480, max(185, proxy.size.height * 0.44)))

            ZStack {
                SkyBackground(isDay: phase.isDay, tint: tint).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        header
                        Spacer(minLength: wide ? 22 : 8)
                        if wide {
                            HStack(spacing: max(30, contentWidth * 0.045)) {
                                instrument(size: instrumentSize)
                                readout(wide: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        } else {
                            VStack(spacing: 12) {
                                instrument(size: instrumentSize)
                                readout(wide: false)
                                    .frame(maxWidth: 540, alignment: .leading)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        Spacer(minLength: 22)
                    }
                    .padding(.horizontal, inset)
                    .padding(.vertical, 18)
                    .frame(maxWidth: 1160 + 2 * inset)
                    .frame(minHeight: proxy.size.height)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .foregroundStyle(.white)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "hourglass")
                .font(.title3.weight(.medium))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text("Dayglass")
                .font(.system(.title2, design: .serif, weight: .medium))
            Spacer()
            Button(action: openSettings) {
                Image(systemName: "slider.horizontal.3")
                    .font(.body.weight(.medium))
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.07), in: Circle())
                    .overlay { Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1) }
            }
            .accessibilityLabel("Dayglass settings")
        }
    }

    private func instrument(size: CGFloat) -> some View {
        ZStack {
            Dial(progress: progress, tint: tint)
            HourglassView(progress: progress, isDay: phase.isDay, animated: animateGlass)
                .frame(width: size * 0.64, height: size * 0.82)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func readout(wide: Bool) -> some View {
        VStack(alignment: .leading, spacing: wide ? 22 : 13) {
            VStack(alignment: .leading, spacing: 6) {
                Label(phase.isDay ? "Daytime" : "Nighttime",
                      systemImage: phase.isDay ? "sun.max.fill" : "moon.stars.fill")
                    .foregroundStyle(tint)
                    .font(.headline)
                Text(date, format: .dateTime.hour().minute())
                    .font(.system(size: wide ? 80 : 64, weight: .regular, design: .serif))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .accessibilityLabel(Text("Local time, \(date, style: .time)"))
                Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.78))
            }

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Day elapsed").font(.headline)
                    Spacer(minLength: 8)
                    Text(progress, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                        .font(.system(.title3, design: .rounded, weight: .semibold))
                        .foregroundStyle(tint)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                GeometryReader { track in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.13))
                        Capsule().fill(LinearGradient(colors: [tint.opacity(0.56), tint],
                                                      startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(0, track.size.width * CGFloat(progress)))
                    }
                }
                .frame(height: 6)
                .accessibilityHidden(true)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 24) {
                        remaining
                        Spacer(minLength: 4)
                        transition
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 12) {
                        remaining
                        transition
                    }
                }
            }
            .padding(wide ? 22 : 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(colors: [.white.opacity(0.10), .white.opacity(0.035)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(.white.opacity(0.15), lineWidth: 1)
            }
        }
    }

    private var remaining: some View {
        let seconds = max(0, day.end.timeIntervalSince(date))
        let minutes = Int(seconds / 60)
        let value = minutes < 1 ? "<1m" : (minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m")
        return VStack(alignment: .leading, spacing: 4) {
            Text("Until midnight").font(.subheadline).foregroundStyle(.white.opacity(0.7))
            Text(value).font(.headline).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var transition: some View {
        let label = phase.isDay ? (usesSun ? "Sunset" : "Night begins") : (usesSun ? "Sunrise" : "Day begins")
        return VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline).foregroundStyle(.white.opacity(0.7))
            if let end = phase.end {
                if end.timeIntervalSince(date) > 86400 {
                    Text(end, format: .dateTime.day().month(.abbreviated).hour().minute())
                        .font(.headline)
                } else {
                    Text(end, style: .time).font(.headline).monospacedDigit()
                }
            } else {
                Text("No change today").font(.headline)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Dial: View {
    let progress: Double
    let tint: Color

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = side * 0.475
            func point(_ fraction: Double, at radius: CGFloat) -> CGPoint {
                let radians = fraction * 2 * Double.pi - Double.pi / 2
                return CGPoint(x: centre.x + CGFloat(cos(radians)) * radius,
                               y: centre.y + CGFloat(sin(radians)) * radius)
            }
            let bounds = CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: bounds), with: .color(.white.opacity(0.13)), lineWidth: 1)
            for hour in 0..<48 {
                let major = hour % 6 == 0
                let fraction = Double(hour) / 48
                var mark = Path()
                mark.move(to: point(fraction, at: radius - 4))
                mark.addLine(to: point(fraction, at: radius - (major ? 13 : 7)))
                context.stroke(mark, with: .color(.white.opacity(major ? 0.38 : 0.17)), lineWidth: 1)
            }
            var arc = Path()
            arc.addArc(center: centre, radius: radius, startAngle: .degrees(-90),
                       endAngle: .degrees(-90 + progress * 360), clockwise: false)
            context.stroke(arc, with: .color(tint.opacity(0.66)), lineWidth: 1.5)
            let tip = point(progress, at: radius)
            for (r, opacity) in [(CGFloat(8), 0.12), (CGFloat(3.6), 1.0)] {
                let dot = CGRect(x: tip.x - r, y: tip.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: dot), with: .color(tint.opacity(opacity)))
            }
        }
    }
}

private struct SkyBackground: View {
    let isDay: Bool
    let tint: Color

    var body: some View {
        ZStack {
            LinearGradient(colors: isDay
                ? [Color(red: 0.14, green: 0.20, blue: 0.25), Color(red: 0.075, green: 0.104, blue: 0.15), Color(red: 0.09, green: 0.09, blue: 0.13)]
                : [Color(red: 0.055, green: 0.085, blue: 0.16), Color(red: 0.028, green: 0.056, blue: 0.12), Color(red: 0.056, green: 0.082, blue: 0.14)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
            GeometryReader { proxy in
                let scale = max(proxy.size.height, proxy.size.width)
                RadialGradient(colors: [tint.opacity(isDay ? 0.14 : 0.10), .clear],
                               center: UnitPoint(x: 0.24, y: 0.44), startRadius: 0, endRadius: scale * 0.58)
            }
            Canvas { context, size in
                // Deterministic positions keep the night sky still when the clock advances.
                if !isDay {
                    for index in 1...65 {
                        let x = size.width * CGFloat((index * 179 + index * index * 3) % 997) / 997
                        let y = size.height * CGFloat((index * 257 + index * index * 9) % 991) / 991
                        let diameter: CGFloat = index.isMultiple(of: 7) ? 1.8 : 1
                        let rect = CGRect(x: x, y: y, width: diameter, height: diameter)
                        context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.19)))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
struct DayDisplay_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            example(hour: 12).previewDisplayName("Midday")
            example(hour: 21).previewDisplayName("Night")
        }
        .previewInterfaceOrientation(.landscapeLeft)
        .preferredColorScheme(.dark)
    }

    private static func example(hour: Int) -> some View {
        let calendar = Calendar.current
        let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return DayDisplay(date: date, day: DayCycle.dayInterval(at: date, calendar: calendar),
                          phase: DayCycle.phase(at: date, settings: TimerSettings(), calendar: calendar),
                          progress: DayCycle.dayProgress(at: date, calendar: calendar),
                          usesSun: false, animateGlass: false, openSettings: {})
    }
}
#endif
