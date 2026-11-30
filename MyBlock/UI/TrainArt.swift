// Pieces of the dark poster screens: the night-stadium background, the hero photo, the round
// record button and the wordmark.

import SwiftUI

/// Night-stadium background: deep navy with soft blue light.
struct StadiumBackdrop: View {
    /// Bright stadium lights at the top right, as on the Train poster.
    var flares = false

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [Color(hex: 0x061A39), Theme.navyDeep, Color(hex: 0x040F24)]),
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

            // Floodlights: a hot core, a white glow and a wide blue bloom. Kept below the status bar.
            if flares {
                let lights: [(x: CGFloat, y: CGFloat, scale: CGFloat)] = [(0.97, 0.16, 1.0), (0.84, 0.205, 0.6), (0.62, 0.24, 0.35)]
                let bloom = Gradient(colors: [Color(hex: 0x6E9BE8, opacity: 0.28), .clear])
                let glow = Gradient(colors: [Color.white.opacity(0.75), Color.white.opacity(0.15), .clear])
                let core = Gradient(colors: [Color.white, Color.white.opacity(0.9), .clear])
                for light in lights {
                    let c = CGPoint(x: w * light.x, y: h * light.y)
                    let layers: [(radius: CGFloat, gradient: Gradient)] = [
                        (w * 0.5 * light.scale, bloom), (w * 0.12 * light.scale, glow), (w * 0.025 * light.scale, core),
                    ]
                    for layer in layers {
                        let rect = CGRect(x: c.x - layer.radius, y: c.y - layer.radius, width: layer.radius * 2, height: layer.radius * 2)
                        ctx.fill(Path(ellipseIn: rect),
                                 with: .radialGradient(layer.gradient, center: c, startRadius: 0, endRadius: layer.radius))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Real athlete photo behind the Train headline, as in the mockup. Graded cool and dark with faded
/// edges, baked into the `HeroAthlete` asset (source: Pexels photo 3764011, Pexels License). No
/// recolouring: the athlete's own red singlet sits naturally next to the orange.
struct HeroPhoto: View {
    static let available = UIImage(named: "HeroAthlete") != nil

    var body: some View {
        if let image = UIImage(named: "HeroAthlete") {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .clipped()
                // Fade out over the lower part of whatever area it's given, so a crop never leaves a hard edge.
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.55),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .accessibilityHidden(true)
        }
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

/// The MyBlock wordmark: "My" white, "Block" orange.
struct Wordmark: View {
    var size: CGFloat = 24
    var body: some View {
        (Text("My").foregroundColor(Theme.white) + Text("Block").foregroundColor(Theme.orange))
            .font(Theme.Fonts.displayFixed(size))
            .accessibilityLabel("MyBlock")
            .accessibilityAddTraits(.isHeader)
    }
}
