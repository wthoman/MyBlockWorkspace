// All visual tokens live here. Views must not hard-code colors, fonts or spacing.
//
// Direction: athletic, night-stadium. Deep navy grounds, one track orange for the primary
// action and highlights, a soft blue as the second data color. Headlines in heavy condensed
// italic (Barlow Condensed), body in Roboto, everything in sentence case. Light grey pages with
// white rounded cards, pill buttons, small bold labels above content.

import CoreText
import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Theme {
    // MARK: Palette (sampled from the design mockup)
    static let white = Color.white
    /// Ink: type, icons, rules on light pages. Also the Train background.
    static let navy = Color(hex: 0x061631)
    /// Header bands (Reps, sheets).
    static let header = Color(hex: 0x1F3C6B)
    /// Train screen, camera chrome.
    static let navyDeep = Color(hex: 0x061631)
    /// Tab bar: the darkest navy.
    static let tabBar = Color(hex: 0x020B1E)
    /// Video frames and thumbnails on light pages.
    static let panel = Color(hex: 0x142D54)
    /// Raised surface on dark grounds (panels, dark buttons).
    static let navyRaised = Color(hex: 0x1A3260)
    /// Track orange: the primary action, highlights, set-position data.
    static let orange = Color(hex: 0xE66737)
    static let orangePressed = Color(hex: 0xC9542A)
    /// Pale orange for older bars in charts.
    static let orangeSoft = Color(hex: 0xFAD8CC)
    /// Soft blue: block-clearance data, secondary accent on dark.
    static let blue = Color(hex: 0x5B8DC9)
    static let blueSoft = Color(hex: 0xBED2E9)
    /// Light grey page behind white cards.
    static let canvas = Color(hex: 0xF2F3F7)
    /// Input fields and secondary buttons.
    static let tint = Color(hex: 0xE6E9F0)

    // MARK: Roles
    static let background = canvas
    static let card = white
    static let surface = tint
    static let text = navy
    static let textMuted = Color(hex: 0x828999)
    static let hairline = navy.opacity(0.1)
    static let accent = orange
    static let accentText = white
    /// Text on dark (navy, camera, video) backgrounds.
    static let onDark = white
    static let onDarkMuted = white.opacity(0.7)

    /// Each graded frame keeps one color everywhere (charts, dots, markers).
    static func color(for kind: FrameKind) -> Color { kind == .set ? orange : blue }

    // MARK: Grades. Each also has its own icon, so color is never the only signal.
    static let gradeGood = Color(hex: 0x2E5AAC)
    static let gradeNear = Color(hex: 0xE0A21B)
    static let gradeOff = Color(hex: 0xD64545)
    static let gradeUnknown = navy.opacity(0.35)

    enum Space {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 40
        /// Side margin of every screen.
        static let gutter: CGFloat = 24
        /// Inside a card.
        static let card: CGFloat = 20
    }

    enum Radius {
        static let sm: CGFloat = 6
        static let md: CGFloat = 10
        static let card: CGFloat = 14
    }

    /// Minimum touch target.
    static let minTouch: CGFloat = 48

    // MARK: Type

    enum Fonts {
        /// Barlow Condensed italic: heavy, slanted, condensed type for headlines and numbers.
        /// Bundled from Google Fonts (SIL Open Font License).
        enum DisplayWeight: String {
            case black = "BarlowCondensed-BlackItalic"
            case extraBold = "BarlowCondensed-ExtraBoldItalic"
        }

        static func display(_ size: CGFloat, relativeTo style: Font.TextStyle = .title, weight: DisplayWeight = .black) -> Font {
            .custom(weight.rawValue, size: size, relativeTo: style)
        }

        /// Fixed-size display type for full-screen start states and the Train poster (no Dynamic Type).
        static func displayFixed(_ size: CGFloat, weight: DisplayWeight = .black) -> Font {
            .custom(weight.rawValue, fixedSize: size)
        }

        static func roboto(_ weight: RobotoWeight, _ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
            .custom(weight.postScriptName, size: size, relativeTo: style)
        }

        /// "Your starts."
        static let screenTitle = display(44, relativeTo: .largeTitle)
        /// Sheet titles.
        static let sheetTitle = display(34, relativeTo: .title)
        /// "Sunday, Nov 29", "Measurements".
        static let sectionTitle = display(19, relativeTo: .headline, weight: .extraBold)
        /// Big numbers (scores).
        static let bigNumber = display(54, relativeTo: .largeTitle)
        /// Medium numbers (setting values, measurement angles).
        static let number = display(28, relativeTo: .title2, weight: .extraBold)
        /// "/4" after a big number.
        static let numberSuffix = display(26, relativeTo: .title2, weight: .extraBold)
        /// Pill button labels.
        static let button = display(19, relativeTo: .body, weight: .extraBold)
        /// Small label above content ("Start log", "Set position"), sentence case.
        static let eyebrow = roboto(.bold, 13, relativeTo: .footnote)

        static let heading = roboto(.bold, 16, relativeTo: .headline)
        static let label = roboto(.medium, 16, relativeTo: .body)
        static let body = roboto(.regular, 15, relativeTo: .body)
        static let small = roboto(.regular, 13, relativeTo: .footnote)
        static let smallBold = roboto(.bold, 13, relativeTo: .footnote)
        /// Plain text buttons ("Done", "Adjust") and tab labels.
        static let textButton = roboto(.bold, 15, relativeTo: .body)
        static let cue = roboto(.bold, 21, relativeTo: .title2)
    }

    enum RobotoWeight {
        case regular, medium, bold, black
        var postScriptName: String {
            switch self {
            case .regular: "Roboto-Regular"
            case .medium: "Roboto-Medium"
            case .bold: "Roboto-Bold"
            case .black: "Roboto-Black"
            }
        }
    }

    /// Full-screen tints behind the start states. Text carries the meaning; color supports it.
    enum Stage {
        static let ready = Color(hex: 0x061631, opacity: 0.72)
        static let marks = Color(hex: 0x061631, opacity: 0.94)
        /// Near-white flash: visible from the blocks and unlike every other state.
        static let set = Color(hex: 0xF1F3F7)
        static let go = Color(hex: 0xE66737)
        static let done = Color(hex: 0x2E5AAC)
        static let failed = Color(hex: 0x061631)
    }
}

/// Registers the bundled fonts (Barlow Condensed, Roboto) once at launch.
enum FontRegistry {
    static func registerBundledFonts() {
        let urls = ["ttf", "otf"].flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

enum TextStyle {
    case title, heading, body, small

    var font: Font {
        switch self {
        case .title: Theme.Fonts.sheetTitle
        case .heading: Theme.Fonts.heading
        case .body: Theme.Fonts.body
        case .small: Theme.Fonts.small
        }
    }

    var color: Color { self == .small ? Theme.textMuted : Theme.text }
}

extension View {
    /// Light system controls (toggles, text fields, disclosure chevrons) on a light page inside the dark window.
    func lightPage() -> some View { environment(\.colorScheme, .light) }

    func textStyle(_ style: TextStyle) -> some View {
        font(style.font).foregroundStyle(style.color).lineSpacing(style == .title ? 0 : 3)
    }
}

extension Grade {
    var color: Color {
        switch self {
        case .green: Theme.gradeGood
        case .yellow: Theme.gradeNear
        case .red: Theme.gradeOff
        case .unknown: Theme.gradeUnknown
        }
    }
}
