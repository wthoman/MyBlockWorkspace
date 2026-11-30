// Block setup: where the athlete's pedals are, in foot lengths from the start line. Feedback
// often says "move the rear block forward", so the setup is saved with every start and shown
// next to its feedback, and it can be changed right there for the next one.

import SwiftUI

/// The two pedal rows, shared by the sheet and Settings.
struct BlockSetupRows: View {
    @Binding var blocks: BlockSetup

    var body: some View {
        VStack(spacing: 0) {
            StepperRow(label: "Front pedal", hint: "Foot lengths from the start line", value: $blocks.front,
                       unit: "", step: BlockSetup.step,
                       min: BlockSetup.frontRange.lowerBound, max: BlockSetup.frontRange.upperBound)
            Rule()
            StepperRow(label: "Rear pedal", hint: "Foot lengths from the start line", value: $blocks.rear,
                       unit: "", step: BlockSetup.step,
                       min: max(BlockSetup.rearRange.lowerBound, blocks.front + 0.5), max: BlockSetup.rearRange.upperBound)
        }
    }
}

/// Small diagram of the two pedals behind the line, scaled to the current setup.
struct BlockDiagram: View {
    let blocks: BlockSetup

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let unit = (w - 40) / BlockSetup.rearRange.upperBound
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.hairline).frame(height: 6)
                    .padding(.trailing, 20)
                Rectangle().fill(Theme.navy).frame(width: 4, height: 44)
                    .offset(x: w - 24)
                pedal(color: Theme.orange, label: "F").offset(x: w - 24 - 4 - blocks.front * unit - 14)
                pedal(color: Theme.blue, label: "R").offset(x: w - 24 - 4 - blocks.rear * unit - 14)
            }
            .frame(maxHeight: .infinity)
            .animation(.easeOut(duration: 0.2), value: blocks)
        }
        .frame(height: 56)
        .accessibilityElement()
        .accessibilityLabel("Front pedal \(BlockSetup.format(blocks.front)) and rear pedal \(BlockSetup.format(blocks.rear)) foot lengths behind the line")
    }

    private func pedal(color: Color, label: String) -> some View {
        Text(label)
            .font(Theme.Fonts.displayFixed(15))
            .foregroundStyle(Theme.white)
            .frame(width: 28, height: 28)
            .background(RoundedRectangle(cornerRadius: 6).fill(color))
    }
}

struct BlockSetupSheet: View {
    @ObservedObject private var store = SettingsStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(eyebrow: "Saved with every start", lead: "Your", accent: "blocks.", titleFont: Theme.Fonts.sheetTitle) {
                DoneButton { dismiss() }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    BlockDiagram(blocks: store.settings.blocks)
                        .card(padding: Theme.Space.xl)
                    BlockSetupRows(blocks: $store.settings.blocks)
                        .padding(.horizontal, Theme.Space.xl)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
                    Text("Measure from the start line to each pedal with your feet, heel to toe. When feedback says to move a block, change it here so your next start is saved with the new setup.")
                        .textStyle(.small)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Theme.Space.xs)
                }
                .padding(.horizontal, Theme.Space.gutter)
                .padding(.top, Theme.Space.xl)
                .padding(.bottom, Theme.Space.xxl)
            }
        }
        .background(Theme.canvas.ignoresSafeArea())
        .lightPage()
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.canvas)
    }
}
