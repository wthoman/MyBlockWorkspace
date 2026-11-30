// Shared pieces: pill buttons with condensed italic caps, white rounded cards on a grey page,
// navy header bands with an orange underline, small tracked uppercase labels.

import SwiftUI

enum ButtonVariant {
    /// Orange pill. One per screen.
    case primary
    /// Navy pill (empty states, light pages where orange is already used).
    case dark
    /// Light grey pill with navy text.
    case secondary
    /// Orange text, no fill, for quiet actions.
    case ghost
    /// Raised navy pill for dark grounds.
    case onDark
}

private struct PressedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Set by `PressStyle` so a label can draw its own pressed state.
    var isPressed: Bool {
        get { self[PressedKey.self] }
        set { self[PressedKey.self] = newValue }
    }
}

/// Hands the pressed state to the label.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.environment(\.isPressed, configuration.isPressed)
    }
}

/// For plain taps (rows, icons): a slight fade while pressed.
struct PressFade: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.55 : 1)
    }
}

/// The look of a button, usable as the label of other controls (PhotosPicker, ShareLink).
struct ButtonLabel: View {
    let label: String
    var variant: ButtonVariant = .primary
    var fill = true
    var compact = false
    var icon: String?
    /// Trailing glyph; nil hides it.
    var arrow: String?
    /// Text color for `.ghost`.
    var ghostColor: Color = Theme.orange
    @Environment(\.isPressed) private var pressed
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            if let icon { Image(systemName: icon).font(.system(size: 15, weight: .bold)) }
            Text(label)
                .font(Theme.Fonts.button)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let arrow { Image(systemName: arrow).font(.system(size: 15, weight: .bold)) }
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, variant == .ghost ? 0 : Theme.Space.xl)
        .frame(maxWidth: fill ? .infinity : nil, minHeight: compact ? Theme.minTouch : 54)
        .background(background, in: Capsule())
        .scaleEffect(pressed && variant != .ghost ? 0.98 : 1)
        .animation(.easeOut(duration: 0.12), value: pressed)
        .opacity(enabled ? 1 : 0.4)
        .contentShape(Capsule())
    }

    private var foreground: Color {
        switch variant {
        case .primary, .dark, .onDark: Theme.white
        case .secondary: Theme.text
        case .ghost: ghostColor.opacity(pressed ? 0.6 : 1)
        }
    }

    private var background: Color {
        switch variant {
        case .primary: pressed ? Theme.orangePressed : Theme.orange
        case .dark: pressed ? Theme.header : Theme.navy
        case .secondary: pressed ? Theme.hairline : Theme.tint
        case .onDark: pressed ? Theme.header : Theme.navyRaised
        case .ghost: .clear
        }
    }
}

struct MBButton: View {
    let label: String
    var variant: ButtonVariant = .primary
    var fill = true
    var compact = false
    var icon: String?
    var arrow: String?
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ButtonLabel(label: label, variant: variant, fill: fill, compact: compact, icon: icon, arrow: arrow)
        }
        .buttonStyle(PressStyle())
        .disabled(disabled)
    }
}

/// Glyph button for small, optional actions (settings, help, flip camera).
struct IconButton: View {
    enum Style {
        /// Navy glyph on a light page.
        case plain
        /// White glyph with a soft shadow, over the camera or video.
        case overlay
        /// White glyph in a raised navy disc, on dark grounds.
        case disc
    }

    let systemName: String
    let label: String
    var style: Style = .plain
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: style == .disc ? 15 : 19, weight: .semibold))
                .foregroundStyle(style == .plain ? Theme.text : Theme.onDark)
                .shadow(color: style == .overlay ? .black.opacity(0.45) : .clear, radius: 3)
                .frame(width: 36, height: 36)
                .background { if style == .disc { Circle().fill(Theme.white.opacity(0.16)) } }
                .frame(width: Theme.minTouch, height: Theme.minTouch)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .accessibilityLabel(label)
    }
}

/// Solid disc with a number or letter.
struct LaneBadge: View {
    let text: String
    var size: CGFloat = 28
    var fill: Color = Theme.navy

    var body: some View {
        Text(text)
            .font(Theme.Fonts.displayFixed(size * 0.58, weight: .black))
            .foregroundStyle(Theme.white)
            .frame(width: size, height: size)
            .background(Circle().fill(fill))
            .accessibilityHidden(true)
    }
}

/// Small sentence-case label above a group of content ("Start log", "Set position").
struct Eyebrow: View {
    let text: String
    var color: Color = Theme.textMuted
    /// Optional colored dot before the text (data series).
    var dot: Color?

    var body: some View {
        HStack(spacing: 6) {
            if let dot { Circle().fill(dot).frame(width: 7, height: 7) }
            Text(text)
                .font(Theme.Fonts.eyebrow)
                .foregroundStyle(color)
        }
    }
}

/// A headline in condensed italic with its last part in orange: "Your **starts.**"
struct TwoToneTitle: View {
    let lead: String
    let accent: String
    var font: Font = Theme.Fonts.screenTitle
    var color: Color = Theme.white

    var body: some View {
        (Text(lead + (lead.isEmpty ? "" : " ")).foregroundColor(color)
            + Text(accent).foregroundColor(Theme.orange))
            .font(font)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Navy band at the top of Reps and the sheets: eyebrow, two-tone title, subtitle, and an
/// orange underline. `trailing` sits top right (Done).
struct HeaderBand<Trailing: View>: View {
    var eyebrow: String?
    let lead: String
    let accent: String
    var subtitle: String?
    var titleFont: Font = Theme.Fonts.screenTitle
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                if let eyebrow { Eyebrow(text: eyebrow, color: Theme.onDark) }
                Spacer()
                trailing()
            }
            .frame(minHeight: 20)
            TwoToneTitle(lead: lead, accent: accent, font: titleFont)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.Fonts.small)
                    .foregroundStyle(Theme.onDarkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.top, Theme.Space.lg)
        .padding(.bottom, Theme.Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.header.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.orange).frame(height: 3) }
    }
}

extension HeaderBand where Trailing == EmptyView {
    init(eyebrow: String? = nil, lead: String, accent: String, subtitle: String? = nil,
         titleFont: Font = Theme.Fonts.screenTitle) {
        self.init(eyebrow: eyebrow, lead: lead, accent: accent, subtitle: subtitle, titleFont: titleFont) { EmptyView() }
    }
}

/// White "Done" text button for header bands.
struct DoneButton: View {
    let action: () -> Void
    var body: some View {
        Button("Done", action: action)
            .font(Theme.Fonts.textButton)
            .foregroundStyle(Theme.white)
            .frame(minWidth: Theme.minTouch, alignment: .trailing)
            .contentShape(Rectangle().inset(by: -12))
    }
}

/// White rounded card on the grey page.
struct CardStyle: ViewModifier {
    var padding: CGFloat = Theme.Space.card
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
    }
}

extension View {
    func card(padding: CGFloat = Theme.Space.card) -> some View { modifier(CardStyle(padding: padding)) }
}

/// Section title in condensed italic with an optional count on the right, over a navy rule.
struct SectionHeading: View {
    let title: String
    var trailing: String?

    var body: some View {
        VStack(spacing: Theme.Space.md) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(Theme.Fonts.sectionTitle)
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let trailing { Eyebrow(text: trailing) }
            }
            Rule(color: Theme.navy, height: 1.5)
        }
    }
}

/// Full-width hairline.
struct Rule: View {
    var color: Color = Theme.hairline
    var height: CGFloat = 1
    var body: some View { Rectangle().fill(color).frame(height: height).accessibilityHidden(true) }
}

/// A labelled value with − and + keys. VoiceOver treats it as one adjustable control.
struct StepperRow: View {
    let label: String
    var hint: String?
    @Binding var value: Double
    var unit = "s"
    let step: Double
    let min: Double
    let max: Double
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Label beside the keys, or above them at the largest text sizes.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.sm))
                                                  : AnyLayout(HStackLayout(spacing: Theme.Space.md))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(Theme.Fonts.label).foregroundStyle(Theme.text)
                if let hint { Text(hint).textStyle(.small).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                key("minus") { set(value - step) }.disabled(value <= min)
                (Text(formatted).font(Theme.Fonts.number).foregroundColor(Theme.text)
                    + Text(unit.isEmpty ? "" : " \(unit)").font(Theme.Fonts.display(18, relativeTo: .body, weight: .extraBold))
                        .foregroundColor(Theme.textMuted))
                    .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: 64)
                key("plus") { set(value + step) }.disabled(value >= max)
            }
            .fixedSize()
        }
        .padding(.vertical, 14)
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(formatted) \(unit == "s" ? "seconds" : unit)")
        .accessibilityHint(hint ?? "")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: set(value + step)
            case .decrement: set(value - step)
            @unknown default: break
            }
        }
    }

    private var formatted: String { value.formatted(.number.precision(.fractionLength(0...1))) }

    private func set(_ v: Double) {
        value = (Swift.min(max, Swift.max(min, v)) * 100).rounded() / 100
    }

    private func key(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.navy)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Theme.tint))
                .frame(width: 44, height: Theme.minTouch)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .opacity(1)
    }
}

extension Binding where Value == Bool {
    /// True while `optional` holds a value; setting false clears it.
    init<T>(isPresent optional: Binding<T?>) {
        self.init(get: { optional.wrappedValue != nil }, set: { if !$0 { optional.wrappedValue = nil } })
    }
}

/// Swipe right from the left edge to go back, like a navigation stack. Runs alongside scrolling.
struct EdgeSwipeBack: ViewModifier {
    let action: () -> Void

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 20, coordinateSpace: .global)
                .onEnded { value in
                    guard value.startLocation.x < 44,
                          value.translation.width > 80,
                          abs(value.translation.height) < abs(value.translation.width) else { return }
                    action()
                }
        )
    }
}

extension View {
    func edgeSwipeBack(_ action: @escaping () -> Void) -> some View { modifier(EdgeSwipeBack(action: action)) }
}
