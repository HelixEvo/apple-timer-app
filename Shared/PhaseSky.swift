import SwiftUI

/// The app and widget use the same sky, with independent framing for their content.
struct PhaseSky: View {
    enum Placement: Equatable {
        case wide, portrait, widget

        var discAnchor: CGPoint {
            switch self {
            case .wide: return CGPoint(x: 0.75, y: 0.20)
            case .portrait: return CGPoint(x: 0.80, y: 0.16)
            case .widget: return CGPoint(x: 0.82, y: 0.21)
            }
        }
    }

    let isDay: Bool
    let placement: Placement

    var body: some View {
        Canvas(opaque: true) { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let bounds = CGRect(origin: .zero, size: size)
            let anchor = placement.discAnchor
            let centre = CGPoint(x: bounds.width * anchor.x, y: bounds.height * anchor.y)
            let shortSide = min(bounds.width, bounds.height)
            let radius = placement == .widget ? shortSide * 0.080 : min(49, shortSide * 0.063)
            let backdrop = Path(bounds)
            let horizon = CGPoint(x: bounds.width * 0.10, y: bounds.height)
            context.fill(backdrop, with: .linearGradient(isDay ? Self.daylight : Self.nightfall,
                                                         startPoint: .zero, endPoint: horizon))
            if isDay {
                Self.drawSun(context, at: centre, radius: radius)
                Self.drawClouds(context, in: bounds, compact: placement == .widget)
            } else {
                Self.drawStars(context, in: bounds, moon: centre, radius: radius, compact: placement == .widget)
                Self.drawMoon(context, at: centre, radius: radius, compact: placement == .widget)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // Explicit sRGB values keep the sky colours independent of the device's appearance.
    private static func rgb(_ hex: Int) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 255) / 255,
              green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }

    private static let daylight = Gradient(stops: [
        .init(color: rgb(0x74BAEC), location: 0),
        .init(color: rgb(0x98CFEF), location: 0.36),
        .init(color: rgb(0xC6E3EB), location: 0.67),
        .init(color: rgb(0xF5E0C6), location: 1)
    ])

    private static let nightfall = Gradient(stops: [
        .init(color: rgb(0x0C152E), location: 0),
        .init(color: rgb(0x162547), location: 0.43),
        .init(color: rgb(0x24365B), location: 0.72),
        .init(color: rgb(0x41496A), location: 1)
    ])

    private static func circle(at p: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: 2 * radius, height: 2 * radius))
    }

    private static func halo(_ c: GraphicsContext, at p: CGPoint, radius: CGFloat, gradient: Gradient) {
        c.fill(circle(at: p, radius: radius), with: .radialGradient(gradient, center: p,
                                                                    startRadius: 0, endRadius: radius))
    }

    private static func drawSun(_ c: GraphicsContext, at p: CGPoint, radius: CGFloat) {
        let air = rgb(0xFFF2CA)
        halo(c, at: p, radius: radius * 3.6, gradient: Gradient(stops: [
            .init(color: air.opacity(0.90), location: 0),
            .init(color: air.opacity(0.58), location: 0.26),
            .init(color: air.opacity(0.21), location: 0.47),
            .init(color: air.opacity(0), location: 1)
        ]))
        let disc = circle(at: p, radius: radius)
        c.fill(disc, with: .linearGradient(Gradient(colors: [rgb(0xFFFDE7), rgb(0xFFF3BC), rgb(0xFFDA8D)]),
                                           startPoint: CGPoint(x: p.x, y: p.y - radius),
                                           endPoint: CGPoint(x: p.x, y: p.y + radius)))
        c.stroke(disc, with: .color(.white.opacity(0.60)), lineWidth: max(0.5, radius * 0.018))
    }

    // A sunlit cloud bank with a softly scalloped crown and a feathered base.
    // Each instance is scaled in points, so its shape holds in Split View.
    private static let cloud = Path { path in
        path.move(to: CGPoint(x: 0, y: 0.80))
        path.addQuadCurve(to: CGPoint(x: 0.15, y: 0.63), control: CGPoint(x: 0.05, y: 0.66))
        path.addCurve(to: CGPoint(x: 0.36, y: 0.43), control1: CGPoint(x: 0.21, y: 0.32),
                      control2: CGPoint(x: 0.31, y: 0.31))
        path.addCurve(to: CGPoint(x: 0.64, y: 0.42), control1: CGPoint(x: 0.42, y: -0.12),
                      control2: CGPoint(x: 0.57, y: -0.04))
        path.addQuadCurve(to: CGPoint(x: 0.79, y: 0.55), control: CGPoint(x: 0.72, y: 0.30))
        path.addCurve(to: CGPoint(x: 1, y: 0.77), control1: CGPoint(x: 0.87, y: 0.49),
                      control2: CGPoint(x: 0.92, y: 0.71))
        path.addQuadCurve(to: CGPoint(x: 0.59, y: 0.92), control: CGPoint(x: 0.87, y: 0.80))
        path.addQuadCurve(to: CGPoint(x: 0, y: 0.80), control: CGPoint(x: 0.20, y: 1))
        path.closeSubpath()
    }

    private static func drawClouds(_ c: GraphicsContext, in b: CGRect, compact: Bool) {
        func bank(x: CGFloat, y: CGFloat, width: CGFloat, depth: CGFloat, opacity: Double, mirror: Bool = false) {
            let w = b.width * width
            let h = w * depth
            let left = b.width * x
            let top = b.height * y
            let shape = cloud.applying(CGAffineTransform(a: mirror ? -w : w, b: 0, c: 0, d: h,
                                                         tx: mirror ? left + w : left, ty: top))
            var softened = c
            softened.addFilter(.blur(radius: min(3.0, max(0.45, h * 0.042))))
            softened.fill(shape, with: .linearGradient(Gradient(colors: [
                .white.opacity(opacity), .white.opacity(opacity * 0.61), .white.opacity(0)
            ]), startPoint: CGPoint(x: left, y: top), endPoint: CGPoint(x: left, y: top + h)))
        }

        if compact {
            bank(x: 0.70, y: 0.53, width: 0.36, depth: 0.22, opacity: 0.31)
            bank(x: -0.20, y: 0.86, width: 0.50, depth: 0.16, opacity: 0.32, mirror: true)
        } else {
            bank(x: -0.16, y: 0.19, width: 0.42, depth: 0.18, opacity: 0.53)
            bank(x: 0.83, y: 0.35, width: 0.29, depth: 0.18, opacity: 0.49, mirror: true)
            bank(x: 0.66, y: 0.39, width: 0.16, depth: 0.09, opacity: 0.28)
            bank(x: -0.18, y: 0.76, width: 0.64, depth: 0.17, opacity: 0.48, mirror: true)
            bank(x: 0.56, y: 0.83, width: 0.56, depth: 0.15, opacity: 0.44)
        }
    }

    private struct Star {
        let x: CGFloat
        let y: CGFloat
        let radius: CGFloat
        let opacity: Double
    }

    private static let stars: [Star] = {
        var state: UInt32 = 0xC41E_571A
        func sample() -> CGFloat {
            state = 1_664_525 &* state &+ 1_013_904_223
            return CGFloat(state) / CGFloat(UInt32.max)
        }
        return (0..<104).map { _ in
            Star(x: sample(), y: sample(), radius: 0.38 + 0.75 * sample(), opacity: 0.30 + 0.52 * Double(sample()))
        }
    }()

    private static func drawStars(_ c: GraphicsContext, in b: CGRect, moon: CGPoint, radius: CGFloat, compact: Bool) {
        let count = compact ? 24 : min(stars.count, max(34, Int(b.width * b.height / 14500)))
        for (index, star) in stars.prefix(count).enumerated() {
            let p = CGPoint(x: b.width * star.x, y: b.height * star.y)
            let dx = moon.x - p.x, dy = moon.y - p.y
            guard dx * dx + dy * dy > radius * radius * 1.8 else { continue }
            let r = compact ? star.radius * 0.72 : star.radius
            let ink = Color.white.opacity(star.opacity * (1 - 0.48 * Double(star.y)))
            c.fill(circle(at: p, radius: r), with: .color(ink))
            if index.isMultiple(of: compact ? 17 : 19) {
                var starburst = Path()
                starburst.move(to: CGPoint(x: p.x, y: p.y - 3.6 * r))
                starburst.addQuadCurve(to: CGPoint(x: p.x + 2.7 * r, y: p.y), control: p)
                starburst.addQuadCurve(to: CGPoint(x: p.x, y: p.y + 3.6 * r), control: p)
                starburst.addQuadCurve(to: CGPoint(x: p.x - 2.7 * r, y: p.y), control: p)
                starburst.addQuadCurve(to: CGPoint(x: p.x, y: p.y - 3.6 * r), control: p)
                c.fill(starburst, with: .color(ink))
            }
        }
    }

    // Two intersecting circular arcs enclose only the illuminated face.
    private static let crescent = Path { path in
        path.move(to: CGPoint(x: 0.8153, y: 0.5790))
        path.addCurve(to: CGPoint(x: -0.3000, y: 0.9539), control1: CGPoint(x: 0.5642, y: 0.9326),
                      control2: CGPoint(x: 0.1137, y: 1.0841))
        path.addCurve(to: CGPoint(x: -1, y: 0.0081), control1: CGPoint(x: -0.7138, y: 0.8238),
                      control2: CGPoint(x: -0.9965, y: 0.4418))
        path.addCurve(to: CGPoint(x: -0.3153, y: -0.9490), control1: CGPoint(x: -1.0035, y: -0.4257),
                      control2: CGPoint(x: -0.7270, y: -0.8122))
        path.addCurve(to: CGPoint(x: -0.3038, y: 0.2248), control1: CGPoint(x: -0.5657, y: -0.5964),
                      control2: CGPoint(x: -0.5611, y: -0.1228))
        path.addCurve(to: CGPoint(x: 0.8153, y: 0.5790), control1: CGPoint(x: -0.0466, y: 0.5725),
                      control2: CGPoint(x: 0.4050, y: 0.7153))
        path.closeSubpath()
    }

    private static func drawMoon(_ c: GraphicsContext, at p: CGPoint, radius: CGFloat, compact: Bool) {
        let moonlight = rgb(0xB6D6FF)
        halo(c, at: p, radius: radius * 2.55, gradient: Gradient(colors: [
            moonlight.opacity(0.17), moonlight.opacity(0.07), moonlight.opacity(0)
        ]))
        let transform = CGAffineTransform(a: radius, b: 0, c: 0, d: radius, tx: p.x, ty: p.y)
        let face = crescent.applying(transform)
        c.fill(face, with: .linearGradient(Gradient(colors: [rgb(0xFFFBDE), rgb(0xEBF0E6), rgb(0xB8D5EB)]),
                                           startPoint: CGPoint(x: p.x, y: p.y - radius),
                                           endPoint: CGPoint(x: p.x, y: p.y + radius)))
        if !compact {
            var details = c
            details.clip(to: face)
            let marks = [CGPoint(x: -0.70, y: -0.08), CGPoint(x: -0.40, y: 0.65), CGPoint(x: -0.56, y: 0.51)]
            let sizes: [CGFloat] = [0.100, 0.070, 0.037]
            for (i, mark) in marks.enumerated() {
                details.fill(circle(at: mark.applying(transform), radius: radius * sizes[i]),
                             with: .color(rgb(0x627C99).opacity(0.11)))
            }
        }
    }
}
