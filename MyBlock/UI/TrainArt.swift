// Backdrop and marks shared by the dark screens: the night-stadium background, the round
// record button on the camera screen, and the wordmark. All drawn in code.

import SwiftUI

/// Night-stadium background: deep navy with soft blue light.
struct StadiumBackdrop: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [Color(hex: 0x0E1E47), Theme.navyDeep, Color(hex: 0x050C22)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))

            // Soft blue pool of light behind the headline.
            let spot = CGPoint(x: w * 0.62, y: h * 0.36)
            // The shape is as big as the gradient, so the light fades out with no visible edge.
            let spotRadius = w * 0.8
            ctx.fill(Path(ellipseIn: CGRect(x: spot.x - spotRadius, y: spot.y - spotRadius, width: spotRadius * 2, height: spotRadius * 2)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0x2E5AAC, opacity: 0.4), .clear]),
                                           center: spot, startRadius: 0, endRadius: spotRadius))

            // Stadium light: soft glows only, low enough to stay clear of the status bar.
            for (cx, cy, scale) in [(0.88, 0.16, 1.0), (0.12, 0.2, 0.7)] {
                let c = CGPoint(x: w * cx, y: h * cy)
                let r = w * 0.55 * scale
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                         with: .radialGradient(Gradient(colors: [Color(hex: 0x6E9BE8, opacity: 0.16), .clear]),
                                               center: c, startRadius: 0, endRadius: r))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The big round start button: orange disc inside a ring.
struct RecordDisc: View {
    var size: CGFloat = 104
    @Environment(\.isPressed) private var pressed
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        ZStack {
            Circle().fill(Theme.navyDeep.opacity(0.6))
            Circle().strokeBorder(Theme.white.opacity(0.9), lineWidth: size * 0.035)
            Circle().strokeBorder(Theme.orange.opacity(0.35), lineWidth: size * 0.05).padding(size * 0.06)
            Circle()
                .fill(RadialGradient(colors: [Color(hex: 0xF4875A), pressed ? Theme.orangePressed : Theme.orange],
                                     center: .init(x: 0.4, y: 0.35), startRadius: 0, endRadius: size * 0.45))
                .padding(size * 0.13)
        }
        .frame(width: size, height: size)
        .scaleEffect(pressed ? 0.96 : 1)
        .animation(.easeOut(duration: 0.12), value: pressed)
        .opacity(enabled ? 1 : 0.5)
    }
}

/// The MYBLOCK wordmark: "MY" white, "BLOCK" orange.
struct Wordmark: View {
    var size: CGFloat = 24
    var body: some View {
        (Text("MY").foregroundColor(Theme.white) + Text("BLOCK").foregroundColor(Theme.orange))
            .font(Theme.Fonts.displayFixed(size))
            .accessibilityLabel("MyBlock")
            .accessibilityAddTraits(.isHeader)
    }
}
