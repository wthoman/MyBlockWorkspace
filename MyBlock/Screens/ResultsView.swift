// The feedback screen, opened straight after recording. It runs the form check itself if it
// hasn't finished yet, then leads with one cue for the next rep, the two scores each with a
// plain next step, and the measurements behind them. Only what the video measured is shown.
// Watching the video (and adjusting frames) is optional, from a button lower down.

import SwiftUI

struct ResultsView: View {
    let repID: UUID
    let onReview: () -> Void
    let onTryAgain: (UUID) -> Void
    let onHome: () -> Void

    @ObservedObject private var store = RepStore.shared
    @State private var images: [FrameKind: UIImage] = [:]
    @State private var note = ""
    @State private var confirmDelete = false
    @State private var showAbout = false
    @State private var analysisError: String?
    @State private var showSettings = false
    @State private var showBlocks = false
    @FocusState private var noteFocused: Bool

    var body: some View {
        if let rep = store.rep(repID) {
            if rep.isAnalyzed {
                content(rep)
            } else {
                checking(rep)
            }
        } else {
            Color.clear.onAppear(perform: onHome)
        }
    }

    // MARK: Checking

    /// Shown for the second or two the form check takes (it usually started while saving).
    private func checking(_ rep: Rep) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            topStrip(rep)
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                Eyebrow(text: "Your feedback", color: Theme.white.opacity(0.85))
                if let analysisError {
                    Text("Couldn't check this start").font(Theme.Fonts.cue).foregroundStyle(Theme.white)
                    Text(analysisError).font(Theme.Fonts.body).foregroundStyle(Theme.white.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack(spacing: Theme.Space.md) {
                        ProgressView().tint(Theme.white)
                        Text("Checking your start…").font(Theme.Fonts.cue).foregroundStyle(Theme.white)
                    }
                    Text("Finding your set position and block clearance in the video.")
                        .font(Theme.Fonts.body).foregroundStyle(Theme.white.opacity(0.9))
                }
            }
            .padding(.horizontal, Theme.Space.gutter)
            .padding(.vertical, Theme.Space.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.orange)
            VStack(spacing: Theme.Space.sm) {
                if analysisError != nil {
                    MBButton(label: "Try the check again", icon: "arrow.clockwise") { Task { await analyze() } }
                    MBButton(label: "Watch the video", variant: .secondary, icon: "play.fill", action: onReview)
                }
                MBButton(label: "Home", variant: .secondary, compact: true, action: onHome)
            }
            .padding(Theme.Space.gutter)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(alignment: .top) {
            VStack(spacing: 0) {
                Theme.canvas.frame(height: 110)
                Theme.canvas
            }
            .ignoresSafeArea()
        }
        .lightPage()
        .task { await analyze() }
    }

    private func analyze() async {
        analysisError = nil
        do {
            try await RepAnalysis.analyzeMissing(repID, store: store)
        } catch {
            analysisError = (error as? AnalysisError)?.errorDescription ?? "Analysis failed. \(error.localizedDescription)"
        }
    }

    /// White top bar, as in the mockup: back home and the rep's time.
    private func topStrip(_ rep: Rep) -> some View {
        HStack {
            IconButton(systemName: "chevron.left", label: "Home", action: onHome)
                .padding(.leading, -Theme.Space.md)
            Spacer(minLength: Theme.Space.sm)
            Text(rep.date.repLabel).font(Theme.Fonts.smallBold).foregroundStyle(Theme.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            IconButton(systemName: "slider.horizontal.3", label: "Settings") { showSettings = true }
                .padding(.trailing, -Theme.Space.md)
        }
        .padding(.horizontal, Theme.Space.gutter)
        .background(Theme.canvas)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Feedback")
    }

    private func content(_ rep: Rep) -> some View {
        let setMetrics = rep.frames[.set]?.metrics
        let clearanceMetrics = rep.frames[.clearance]?.metrics
        let cue = Coaching.mainCue(set: setMetrics, clearance: clearanceMetrics)

        return ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                topStrip(rep)

                // One thing to work on: the orange band.
                VStack(alignment: .leading, spacing: Theme.Space.md) {
                    Eyebrow(text: "Next start", color: Theme.white.opacity(0.85))
                    Text(cue.text)
                        .font(Theme.Fonts.cue)
                        .lineSpacing(3)
                        .foregroundStyle(Theme.white)
                        .fixedSize(horizontal: false, vertical: true)
                    if let kind = cue.kind {
                        Text("From your \(kind.title.lowercased())").font(Theme.Fonts.small).foregroundStyle(Theme.white.opacity(0.85))
                    }
                }
                .padding(.horizontal, Theme.Space.gutter)
                .padding(.vertical, Theme.Space.xxl)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.orange)
                .accessibilityElement(children: .combine)

                VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                    if rep.source == .imported {
                        Label("Imported clip: MyBlock guessed which frames to check. Watch the video to adjust them.",
                              systemImage: "info.circle")
                            .textStyle(.small)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // Both parts of the start, one after the other: nothing hidden behind a tap.
                    ForEach(FrameKind.allCases) { kind in
                        section(rep, kind: kind)
                            .id("section-\(kind.rawValue)")
                    }

                    blocksCard(rep)
                        .id("blocks")

                    aboutSection(rep)

                    noteField(rep)

                    VStack(spacing: Theme.Space.sm) {
                        MBButton(label: "Try again", icon: "arrow.counterclockwise") { onTryAgain(rep.sessionID) }
                        MBButton(label: "Watch the video", variant: .secondary, icon: "play.fill", action: onReview)
                        Text("Optional: step through your start and adjust the checked frames.")
                            .textStyle(.small)
                        VStack(alignment: .leading, spacing: 0) {
                            ShareLink(item: store.videoURL(for: rep)) {
                                quietRow("Share the original video", icon: "square.and.arrow.up")
                            }
                            .buttonStyle(PressFade())
                            Rule()
                            Button { confirmDelete = true } label: {
                                quietRow("Delete this start", icon: "trash", color: Theme.gradeOff)
                            }
                            .buttonStyle(PressFade())
                            Rule()
                            Button(action: onHome) { quietRow("Home", icon: "house") }
                                .buttonStyle(PressFade())
                        }
                        .padding(.horizontal, Theme.Space.lg)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
                        .padding(.top, Theme.Space.sm)
                        Text("Shared videos are the original recording, without the skeleton or results.")
                            .textStyle(.small)
                    }
                }
                .padding(.horizontal, Theme.Space.gutter)
                .padding(.top, Theme.Space.xxl)
            }
            .padding(.bottom, Theme.Space.xxxl)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(alignment: .top) {
            // Navy behind the status bar and any top overscroll.
            VStack(spacing: 0) {
                Theme.canvas.frame(height: 110)
                Theme.canvas
            }
            .ignoresSafeArea()
        }
        #if DEBUG
        // Screenshot helper: `-debugScrollBlocks YES` scrolls to the blocks card.
        .onAppear {
            if UserDefaults.standard.bool(forKey: "debugScrollBlocks") { proxy.scrollTo("blocks", anchor: .top) }
            if let target = UserDefaults.standard.string(forKey: "debugScrollFeedback") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { proxy.scrollTo(target, anchor: .top) }
            }
        }
        #endif
        }
        .scrollDismissesKeyboard(.interactively)
        .lightPage()
        .task(id: rep.frames.map { "\($0.key.rawValue)\($0.value.time)" }.sorted().joined()) { await loadImages(rep) }
        .onAppear { note = rep.note }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showBlocks) { BlockSetupSheet() }
        .confirmationDialog("Delete this start?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                store.delete(rep.id)
                onHome()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The video, note and results will be removed from this iPhone.")
        }
    }

    private func quietRow(_ title: String, icon: String, color: Color = Theme.text) -> some View {
        HStack {
            Text(title).font(Theme.Fonts.label).foregroundStyle(color)
            Spacer()
            Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(color)
        }
        .frame(minHeight: Theme.minTouch)
        .contentShape(Rectangle())
    }

    // MARK: Blocks

    /// The block setup this start was recorded with, and a way to change it for the next one.
    private func blocksCard(_ rep: Rep) -> some View {
        let current = SettingsStore.shared.settings.blocks
        let used = rep.blockSetup
        return VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack(alignment: .firstTextBaseline) {
                Text("Your blocks").font(Theme.Fonts.heading).foregroundStyle(Theme.text)
                Spacer()
                Text("foot lengths from the line").font(Theme.Fonts.small).foregroundStyle(Theme.textMuted)
            }
            if let used {
                BlockDiagram(blocks: used)
                HStack(spacing: Theme.Space.xl) {
                    blockValue("Front", used.front, color: Theme.orange)
                    blockValue("Rear", used.rear, color: Theme.blue)
                    Spacer()
                }
                if used != current {
                    Text("Your blocks are set to \(current.short) now.").font(Theme.Fonts.small).foregroundStyle(Theme.textMuted)
                }
            } else {
                Text("This start was recorded before block setup was saved. Set your blocks so the next start keeps a record.")
                    .textStyle(.small)
                    .fixedSize(horizontal: false, vertical: true)
            }
            MBButton(label: "Change for next start", variant: .secondary, compact: true, icon: "slider.horizontal.below.rectangle") {
                showBlocks = true
            }
        }
        .card(padding: Theme.Space.xl)
    }

    private func blockValue(_ label: String, _ value: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(Theme.Fonts.smallBold).foregroundStyle(color)
            Text(BlockSetup.format(value)).font(Theme.Fonts.number).foregroundStyle(Theme.text)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Sections

    /// One part of the start as a single card: the score, a breakdown bar, the frame, the next step,
    /// then each measurement against its recommended range.
    @ViewBuilder private func section(_ rep: Rep, kind: FrameKind) -> some View {
        if let frame = rep.frames[kind] {
            let metrics = frame.metrics
            let summary = FrameSummary(metrics: metrics)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    HStack(alignment: .firstTextBaseline) {
                        HStack(spacing: Theme.Space.sm) {
                            KeyDot(color: Theme.color(for: kind), size: 10)
                            Text(kind.title).font(Theme.Fonts.sectionTitle).foregroundStyle(Theme.text)
                                .accessibilityAddTraits(.isHeader)
                        }
                        Spacer(minLength: Theme.Space.sm)
                        if summary.canAssess {
                            (Text("\(summary.inRange)").font(Theme.Fonts.number).foregroundColor(Theme.text)
                                + Text(" of \(summary.assessed) in range").font(Theme.Fonts.small).foregroundColor(Theme.textMuted))
                                .fixedSize()
                        }
                    }
                    if summary.canAssess {
                        BreakdownBar(metrics: metrics)
                    } else {
                        Text("Couldn't measure this frame. Film side-on with your whole body in view.")
                            .textStyle(.small)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    frameImage(frame, kind: kind, metrics: metrics)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Coaching.frameCaption(kind: kind, time: frame.time, gunTime: rep.gunTime, adjusted: frame.adjusted))
                            .textStyle(.small)
                            .fixedSize(horizontal: false, vertical: true)
                        if let note = summary.confidenceNote {
                            Label(note, systemImage: "eye.slash").textStyle(.small)
                        }
                    }

                    if summary.canAssess {
                        HStack(alignment: .top, spacing: Theme.Space.md) {
                            Image(systemName: "arrow.forward.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Theme.color(for: kind))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Next step").font(Theme.Fonts.smallBold).foregroundStyle(Theme.textMuted)
                                Text(Coaching.nextStep(for: metrics))
                                    .font(Theme.Fonts.heading).foregroundStyle(Theme.text)
                                    .lineSpacing(2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(Theme.Space.lg)
                        .background(Theme.canvas, in: RoundedRectangle(cornerRadius: Theme.Radius.md))
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(Theme.Space.card)

                ForEach(metrics) { metric in
                    Rule().padding(.horizontal, Theme.Space.card)
                    MetricRow(metric: metric).padding(.horizontal, Theme.Space.card)
                }
            }
            .padding(.bottom, Theme.Space.sm)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
        }
    }

    private func frameImage(_ frame: RepFrame, kind: FrameKind, metrics: [MetricResult]) -> some View {
        ZStack {
            if let image = images[kind] {
                Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
                    .overlay {
                        if let pose = frame.pose { SkeletonOverlay(pose: pose, metrics: metrics) }
                    }
            } else {
                Theme.panel.aspectRatio(16 / 9, contentMode: .fit)
                ProgressView().tint(Theme.white)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Theme.panel)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
        .accessibilityLabel("\(kind.title) frame with detected skeleton")
    }

    // MARK: About

    private func aboutSection(_ rep: Rep) -> some View {
        DisclosureGroup(isExpanded: $showAbout) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("“Coaches aim for” ranges are typical values from sprint research and coaching. Good starters vary, so treat them as a guide for your setup rather than one ideal position.")
                Text("Angles come from one frame of a side-on video. A tilted phone, or one not square to the lane, shifts them. Vision doesn't see heels or toes, so foot position isn't measured.")
                Text("Anything that couldn't be measured says so and doesn't count against you.")
                if rep.gunTime != nil {
                    Text("Times from the gun are estimated from the phone's clocks (±\(String(format: "%.2f", rep.gunTimeUncertainty ?? 0.05)) s). They aren't a reaction time or a false-start call.")
                }
            }
            .textStyle(.small)
            .padding(.top, Theme.Space.sm)
        } label: {
            Text("About these results").font(Theme.Fonts.heading).foregroundStyle(Theme.text)
        }
        .tint(Theme.navy)
        .card()
    }

    // MARK: Note

    private func noteField(_ rep: Rep) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Eyebrow(text: "Note")
            TextField("Add a short note (blocks, wind, how it felt)", text: $note, axis: .vertical)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.text)
                .lineLimit(1...3)
                .focused($noteFocused)
                .submitLabel(.done)
                .padding(Theme.Space.md)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.md))
                .onChange(of: note) { _, value in
                    if value.count > 140 { note = String(value.prefix(140)) }
                    if value.contains("\n") {
                        note = value.replacingOccurrences(of: "\n", with: "")
                        noteFocused = false
                    }
                }
                .onChange(of: noteFocused) { _, focused in
                    if !focused { saveNote(rep) }
                }
                .onDisappear { saveNote(rep) }
        }
    }

    private func saveNote(_ rep: Rep) {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var current = store.rep(rep.id), current.note != trimmed else { return }
        current.note = trimmed
        try? store.update(current)
    }

    private func loadImages(_ rep: Rep) async {
        let url = store.videoURL(for: rep)
        for (kind, frame) in rep.frames {
            if let image = try? await FrameAnalyzer.image(videoURL: url, time: frame.time) {
                images[kind] = UIImage(cgImage: image)
            }
        }
    }
}

/// One measurement: name and value, where it sits against the recommended range, and (only when it
/// needs attention) what to do about it.
private struct MetricRow: View {
    let metric: MetricResult
    private static let iconWidth: CGFloat = 22

    var body: some View {
        let spec = Scoring.spec(for: metric.id)
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.md) {
                Image(systemName: metric.grade.icon)
                    .foregroundStyle(metric.grade.color)
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: Self.iconWidth)
                    .accessibilityHidden(true)
                Text(metric.label).font(Theme.Fonts.heading).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Theme.Space.sm)
                if let value = metric.value {
                    Text("\(value)°").font(Theme.Fonts.number).foregroundStyle(Theme.text)
                } else {
                    Text("Not measured").font(Theme.Fonts.smallBold).foregroundStyle(Theme.textMuted)
                }
            }
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                if let spec, metric.value != nil {
                    RangeBar(value: metric.value.map(Double.init), green: spec.green, yellow: spec.yellow, grade: metric.grade)
                }
                (Text(metric.grade.word).font(Theme.Fonts.smallBold).foregroundColor(Theme.text)
                    + Text("  ·  Coaches aim for \(metric.target)").font(Theme.Fonts.small).foregroundColor(Theme.textMuted))
                    .fixedSize(horizontal: false, vertical: true)
                if metric.grade == .yellow || metric.grade == .red || metric.grade == .unknown {
                    Text(metric.cue).textStyle(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, Self.iconWidth + Theme.Space.md)
        }
        .padding(.vertical, Theme.Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(metric.label), \(metric.value.map { "\($0) degrees" } ?? "not measured"), \(metric.grade.word). Coaches aim for \(metric.target). \(metric.grade == .green ? "" : metric.cue)")
    }
}
