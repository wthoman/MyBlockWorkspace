// The four-step walkthrough shown before the first rep, and the same steps as a reference sheet
// from the "?" buttons. New testers missed their start because they didn't know what would
// happen; each page shows one step in the order it happens.

import SwiftUI

struct GuideStep: Identifiable {
    let id: Int
    let title: String
    let text: String
}

@MainActor
func guideSteps(_ settings: StartSettings) -> [GuideStep] {
    let walk = Int(settings.prepSeconds.rounded())
    let after = settings.postGunSeconds.formatted(.number.precision(.fractionLength(0...1)))
    let commands = settings.voiceCommands
        ? "“On your marks”: settle into your blocks. “Set”: rise and hold still. Then the gun: go."
        : "Two rising notes: settle into your blocks. One note: rise and hold still. Then the gun: go."
    return [
        GuideStep(id: 0, title: "Set up your phone",
                  text: "Stand it 3–5 m to the side of your blocks at hip height, camera facing your lane, with your whole body in view. Tap your blocks on the screen so MyBlock follows you, not people behind you."),
        GuideStep(id: 1, title: "Tap Start, walk to your blocks",
                  text: "You get \(walk) seconds. A voice says “Walk to your blocks” and the screen counts down. The countdown is only your walk, not the start."),
        GuideStep(id: 2, title: "Listen for the starter",
                  text: "\(commands) You don't need to look at the phone."),
        GuideStep(id: 3, title: "Your feedback opens by itself",
                  text: "Recording stops \(after) s after the gun and a voice says “Done”. Walk back to the phone to see your scores and what to fix on the next rep."),
    ]
}

/// Swipeable walkthrough. Shown before the first rep; its last button starts that rep.
struct WalkthroughView: View {
    var finishLabel = "Start my first rep"
    let onFinish: () -> Void
    let onSkip: () -> Void

    @State private var page = 0
    @ObservedObject private var soundTest = SoundTest.shared
    @ObservedObject private var settingsStore = SettingsStore.shared

    var body: some View {
        let steps = guideSteps(settingsStore.settings)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Wordmark()
                Spacer()
                Button("Skip", action: onSkip)
                    .font(Theme.Fonts.textButton)
                    .foregroundStyle(Theme.onDarkMuted)
                    .frame(minWidth: Theme.minTouch, minHeight: Theme.minTouch)
            }
            .padding(.horizontal, Theme.Space.gutter)
            .padding(.bottom, Theme.Space.sm)

            TabView(selection: $page) {
                ForEach(steps) { step in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            WalkthroughArt(step: step.id, settings: settingsStore.settings)
                                .frame(height: 290)
                                .frame(maxWidth: .infinity)
                                .background(Theme.navyRaised.opacity(0.6))
                                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
                            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                                HStack(spacing: Theme.Space.sm) {
                                    Rectangle().fill(Theme.orange).frame(width: 18, height: 2)
                                    Eyebrow(text: "Step \(step.id + 1) of \(steps.count)", color: Theme.orange)
                                }
                                Text(step.title.uppercased())
                                    .font(Theme.Fonts.sheetTitle)
                                    .foregroundStyle(Theme.white)
                                    .minimumScaleFactor(0.6)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityAddTraits(.isHeader)
                                Text(step.text)
                                    .font(Theme.Fonts.body)
                                    .foregroundStyle(Theme.onDarkMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                                if step.id == 2 {
                                    Button { soundTest.play(startSound: settingsStore.settings.startSound) } label: {
                                        ButtonLabel(label: soundTest.isPlaying ? "Playing…" : "Hear a start", variant: .onDark,
                                                    fill: false, compact: true, icon: "speaker.wave.2.fill")
                                    }
                                    .buttonStyle(PressStyle())
                                    .disabled(soundTest.isPlaying)
                                    .padding(.top, Theme.Space.sm)
                                }
                            }
                            .padding(.top, Theme.Space.xl)
                        }
                        .padding(.horizontal, Theme.Space.gutter)
                        .frame(maxWidth: 600)
                        .frame(maxWidth: .infinity)
                    }
                    .tag(step.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: Theme.Space.sm) {
                ForEach(steps) { step in
                    Capsule()
                        .fill(step.id <= page ? Theme.orange : Theme.white.opacity(0.2))
                        .frame(height: 4)
                }
            }
            .padding(.horizontal, Theme.Space.gutter)
            .padding(.bottom, Theme.Space.lg)
            .accessibilityElement()
            .accessibilityLabel("Step \(page + 1) of \(steps.count)")
            .animation(.easeInOut(duration: 0.25), value: page)

            MBButton(label: page < steps.count - 1 ? "Next" : finishLabel,
                     icon: page < steps.count - 1 ? nil : "smallcircle.filled.circle") {
                if page < steps.count - 1 {
                    withAnimation { page += 1 }
                } else {
                    onFinish()
                }
            }
            .padding(.horizontal, Theme.Space.gutter)
            .padding(.bottom, Theme.Space.lg)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .padding(.top, Theme.Space.sm)
        .background(StadiumBackdrop())
        #if DEBUG
        // Screenshot helper: `-debugWalkthroughPage 2` opens step 3.
        .onAppear { page = min(3, max(0, UserDefaults.standard.integer(forKey: "debugWalkthroughPage"))) }
        #endif
    }
}

/// One picture per step, drawn from the app's own pieces so it looks like what the athlete will see.
private struct WalkthroughArt: View {
    let step: Int
    let settings: StartSettings

    var body: some View {
        switch step {
        case 0: PlacementDiagram(highlight: 0)
        case 1: countdown
        case 2: commands
        default: feedback
        }
    }

    /// The get-ready screen: the walk, the number, and that it's not the start.
    private var countdown: some View {
        VStack(spacing: Theme.Space.sm) {
            Text("WALK TO YOUR BLOCKS")
                .font(Theme.Fonts.displayFixed(24))
                .foregroundStyle(Theme.white)
            ZStack {
                Circle().stroke(Theme.white.opacity(0.15), lineWidth: 8)
                Circle().trim(from: 0, to: 0.72)
                    .stroke(Theme.orange, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(settings.prepSeconds.rounded()))")
                    .font(Theme.Fonts.displayFixed(84))
                    .foregroundStyle(Theme.orange)
            }
            .frame(width: 140, height: 140)
            Text("Then listen for “On your marks”")
                .font(Theme.Fonts.smallBold)
                .foregroundStyle(Theme.onDarkMuted)
        }
        .accessibilityElement(children: .combine)
    }

    /// The three commands in order.
    private var commands: some View {
        VStack(spacing: Theme.Space.md) {
            commandRow(icon: "speaker.wave.2.fill", text: settings.voiceCommands ? "“ON YOUR MARKS”" : "TWO NOTES", hint: "Into your blocks")
            Image(systemName: "chevron.down").foregroundStyle(Theme.onDarkMuted)
            commandRow(icon: "speaker.wave.2.fill", text: settings.voiceCommands ? "“SET”" : "ONE NOTE", hint: "Rise and hold")
            Image(systemName: "chevron.down").foregroundStyle(Theme.onDarkMuted)
            commandRow(icon: "bolt.fill", text: settings.startSound == .gun ? "BANG" : "BEEP", hint: "Go!", accent: true)
        }
        .padding(.horizontal, Theme.Space.xl)
        .accessibilityElement(children: .combine)
    }

    private func commandRow(icon: String, text: String, hint: String, accent: Bool = false) -> some View {
        HStack(spacing: Theme.Space.md) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(accent ? Theme.white : Theme.orange)
                .frame(width: 36, height: 36)
                .background(Circle().fill(accent ? Theme.orange : Theme.navyDeep))
            Text(text).font(Theme.Fonts.displayFixed(24)).foregroundStyle(Theme.white)
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer()
            Text(hint).font(Theme.Fonts.small).foregroundStyle(Theme.onDarkMuted)
        }
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, 6)
        .background(Capsule().fill(Theme.navyDeep.opacity(0.6)))
    }

    /// A miniature feedback screen.
    private var feedback: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "Next rep", color: Theme.white.opacity(0.85))
                Text("Bring your hips back and down toward your heels.")
                    .font(Theme.Fonts.heading)
                    .foregroundStyle(Theme.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.Space.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.orange)
            HStack(alignment: .top, spacing: Theme.Space.md) {
                miniScore(.set, "3", "4", "Keep your front knee here")
                miniScore(.clearance, "2", "3", "Push all the way through")
            }
            .padding(Theme.Space.md)
            .background(Theme.white)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
        .padding(Theme.Space.xl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example feedback: a cue for the next rep and two scores with next steps.")
    }

    private func miniScore(_ kind: FrameKind, _ good: String, _ total: String, _ next: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Eyebrow(text: kind.shortTitle, dot: Theme.color(for: kind))
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(good).font(Theme.Fonts.displayFixed(34))
                Text("/\(total)").font(Theme.Fonts.displayFixed(18, weight: .extraBold)).foregroundStyle(Theme.textMuted)
            }
            .foregroundStyle(Theme.text)
            Text(next).font(Theme.Fonts.small).foregroundStyle(Theme.textMuted).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The walkthrough steps on demand, from the "?" on the Start or camera screen.
struct SetupGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var soundTest = SoundTest.shared
    @ObservedObject private var settingsStore = SettingsStore.shared

    var body: some View {
        let steps = guideSteps(settingsStore.settings)
        VStack(spacing: 0) {
            HeaderBand(eyebrow: "How a rep works", lead: "Four", accent: "steps.", titleFont: Theme.Fonts.sheetTitle) {
                DoneButton { dismiss() }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    PlacementDiagram(highlight: nil).frame(height: 250)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card))
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(steps) { step in
                            VStack(alignment: .leading, spacing: 0) {
                                if step.id > 0 { Rule() }
                                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.lg) {
                                    LaneBadge(text: "\(step.id + 1)", size: 28, fill: step.id == steps.count - 1 ? Theme.orange : Theme.navy)
                                        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
                                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                                        Text(step.title).textStyle(.heading)
                                        Text(step.text).textStyle(.body).fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                .padding(.vertical, Theme.Space.md)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, Theme.Space.lg)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
                    Text("Turn your volume up before you walk away. A call or alert can still interrupt a start; if it does, MyBlock stops and plays three falling notes.")
                        .textStyle(.small)
                        .fixedSize(horizontal: false, vertical: true)
                    MBButton(label: soundTest.isPlaying ? "Playing…" : "Hear a start", variant: .secondary,
                             compact: true, icon: "speaker.wave.2.fill", disabled: soundTest.isPlaying) {
                        soundTest.play(startSound: settingsStore.settings.startSound)
                    }
                }
                .padding(.horizontal, Theme.Space.gutter)
                .padding(.top, Theme.Space.xl)
                .padding(.bottom, Theme.Space.xxl)
            }
        }
        .background(Theme.canvas.ignoresSafeArea())
        .lightPage()
        .presentationDetents([.large])
        .presentationBackground(Theme.canvas)
    }
}
