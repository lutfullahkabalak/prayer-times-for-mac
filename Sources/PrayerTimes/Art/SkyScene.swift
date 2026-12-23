import AppKit
import SwiftUI

/// Sky colors for one prayer time. All palettes are dark enough for white text.
struct SkyPalette {
    let top: Color
    let middle: Color
    let bottom: Color

    static func palette(for prayer: Prayer) -> SkyPalette {
        switch prayer {
        case .imsak: SkyPalette(top: rgb(0x10194A), middle: rgb(0x2A3A7C), bottom: rgb(0x5B6BB0))
        case .gunes: SkyPalette(top: rgb(0x34508F), middle: rgb(0x9A526C), bottom: rgb(0xD8734A))
        case .ogle: SkyPalette(top: rgb(0x0B55B4), middle: rgb(0x1D6CCB), bottom: rgb(0x3F8EDF))
        case .ikindi: SkyPalette(top: rgb(0x3E659C), middle: rgb(0x9B6640), bottom: rgb(0xC97A2B))
        case .aksam: SkyPalette(top: rgb(0x36205E), middle: rgb(0x93305C), bottom: rgb(0xD65A36))
        case .yatsi: SkyPalette(top: rgb(0x070B20), middle: rgb(0x131B46), bottom: rgb(0x263469))
        }
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// A still, quiet sky: gradient, one light source and a soft horizon.
struct SkyScene: View {
    let prayer: Prayer

    var body: some View {
        Canvas { context, size in
            let palette = SkyPalette.palette(for: prayer)
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(
                    Gradient(colors: [palette.top, palette.middle, palette.bottom]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            switch prayer {
            case .imsak:
                drawStars(in: &context, size: size, count: 10)
                drawMoon(in: &context, size: size, y: 0.5)
            case .yatsi:
                drawStars(in: &context, size: size, count: 26)
                drawMoon(in: &context, size: size, y: 0.4)
            case .gunes: drawSun(in: &context, size: size, y: 0.78, color: Color(red: 1, green: 0.86, blue: 0.6))
            case .ogle: drawSun(in: &context, size: size, y: 0.3, color: .white)
            case .ikindi: drawSun(in: &context, size: size, y: 0.55, color: Color(red: 1, green: 0.88, blue: 0.62))
            case .aksam: drawSun(in: &context, size: size, y: 0.86, color: Color(red: 1, green: 0.72, blue: 0.5))
            }
            drawHorizon(in: &context, size: size)
        }
        .flipsForRightToLeftLayoutDirection(true)
        .accessibilityHidden(true)
    }

    /// Keeps the light clear of the text: between name and time on wide cards, above the progress bar
    /// on the tall card, and under the time in square cells.
    private func lightCenter(_ size: CGSize, y: CGFloat) -> CGPoint {
        if size.width < size.height * 2 {
            return CGPoint(x: size.width * 0.78, y: size.height * max(y, 0.62))
        }
        return CGPoint(x: size.width * 0.6, y: size.height * (size.height > 60 ? 0.34 : y))
    }

    private func lightRadius(_ size: CGSize) -> CGFloat { min(size.height * 0.12 + 3, 13) }

    private func drawStars(in context: inout GraphicsContext, size: CGSize, count: Int) {
        for index in 0..<count {
            let x = CGFloat((index * 379 + 131) % 997) / 997 * size.width
            let y = CGFloat((index * 557 + 71) % 853) / 853 * size.height * 0.7
            let diameter = 0.8 + CGFloat(index % 3) * 0.45
            let rect = CGRect(x: x, y: y, width: diameter, height: diameter)
            context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.35 + Double(index % 4) * 0.13)))
        }
    }

    private func drawGlow(in context: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(
                Gradient(colors: [color.opacity(0.45), color.opacity(0)]),
                center: center,
                startRadius: 0,
                endRadius: radius
            )
        )
    }

    private func drawSun(in context: inout GraphicsContext, size: CGSize, y: CGFloat, color: Color) {
        let center = lightCenter(size, y: y)
        let radius = lightRadius(size)
        drawGlow(in: &context, center: center, radius: radius * 5, color: color)
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.92)))
    }

    private func drawMoon(in context: inout GraphicsContext, size: CGSize, y: CGFloat) {
        let center = lightCenter(size, y: y)
        let radius = lightRadius(size)
        drawGlow(in: &context, center: center, radius: radius * 3.5, color: .white.opacity(0.6))
        let disc = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        let bite = Path(ellipseIn: CGRect(x: center.x - radius * 0.45, y: center.y - radius * 1.2, width: radius * 1.7, height: radius * 1.7))
        context.fill(disc.subtracting(bite), with: .color(.white.opacity(0.92)))
    }

    private func drawHorizon(in context: inout GraphicsContext, size: CGSize) {
        func hill(_ start: CGFloat, _ first: CGFloat, _ second: CGFloat, _ end: CGFloat) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height * start))
            path.addCurve(
                to: CGPoint(x: size.width, y: size.height * end),
                control1: CGPoint(x: size.width * 0.35, y: size.height * first),
                control2: CGPoint(x: size.width * 0.65, y: size.height * second)
            )
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.closeSubpath()
            return path
        }
        context.fill(hill(0.86, 0.72, 0.98, 0.8), with: .color(.black.opacity(0.12)))
        context.fill(hill(0.94, 1.0, 0.8, 0.92), with: .color(.black.opacity(0.14)))
    }
}
