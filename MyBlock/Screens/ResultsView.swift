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
    @State private var active: FrameKind = .set
    @State private var images: [FrameKind: UIImage] = [:]
    @State private var note = ""
    @State private var confirmDelete = false
    @State private var showAbout = false
    @State private var analysisError: String?
    @FocusState private var noteFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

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
                    Text("Couldn't check this rep").font(Theme.Fonts.cue).foregroundStyle(Theme.white)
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
                Theme.header.frame(height: 110)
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

    /// Navy strip: home and the rep's time.
    private func topStrip(_ rep: Rep) -> some View {
        HStack {
            IconButton(systemName: "chevron.left", label: "Home", style: .overlay, action: onHome)
                .padding(.leading, -Theme.Space.md)
            Text("FEEDBACK")
                .font(Theme.Fonts.sectionTitle)
                .foregroundStyle(Theme.white)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Theme.Space.sm)
            Text(rep.date.repLabel).font(Theme.Fonts.smallBold).foregroundStyle(Theme.onDarkMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, Theme.Space.gutter)
        .background(Theme.header)
    }

    private func content(_ rep: Rep) -> some View {
        let setMetrics = rep.frames[.set]?.metrics
        let clearanceMetrics = rep.frames[.clearance]?.metrics
        let cue = Coaching.mainCue(set: setMetrics, clearance: clearanceMetrics)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                topStrip(rep)

                // One thing to work on: the orange band.
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Eyebrow(text: "Next rep", color: Theme.white.opacity(0.85))
                    Text(cue.text)
                        .font(Theme.Fonts.cue)
                        .foregroundStyle(Theme.white)
                        .fixedSize(horizontal: false, vertical: true)
                    if let kind = cue.kind {
                        Text("From your \(kind.title.lowercased())").font(Theme.Fonts.small).foregroundStyle(Theme.white.opacity(0.85))
                    }
                }
                .padding(.horizontal, Theme.Space.gutter)
                .padding(.vertical, Theme.Space.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.orange)
                .accessibilityElement(children: .combine)

                // Set position and clearance, separately: side by side, or stacked at the largest text sizes
                // so labels like "Block clearance" never break mid-word.
                let stacked = typeSize.isAccessibilitySize
                let tiles = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
                                    : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
                tiles {
                    ForEach(FrameKind.allCases) { kind in
                        SummaryTile(kind: kind, metrics: rep.frames[kind]?.metrics ?? [], selected: active == kind,
                                    stacked: stacked) {
                            active = kind
                        }
                        if kind == .set {
                            if stacked { Rule() } else { Rectangle().fill(Theme.hairline).frame(width: 1) }
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Space.gutter)
                .padding(.top, Theme.Space.lg)
                .background(Theme.card)

                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    if rep.source == .imported {
                        Label("Imported clip: MyBlock guessed which frames to check. Watch the video to adjust them.",
                              systemImage: "info.circle")
                            .textStyle(.small)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    frameDetail(rep, kind: active)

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
                                quietRow("Delete this rep", icon: "trash", color: Theme.gradeOff)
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
                .padding(.top, Theme.Space.xl)
            }
            .padding(.bottom, Theme.Space.xxl)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(alignment: .top) {
            // Navy behind the status bar and any top overscroll.
            VStack(spacing: 0) {
                Theme.header.frame(height: 110)
                Theme.canvas
            }
            .ignoresSafeArea()
        }
        .scrollDismissesKeyboard(.interactively)
        .lightPage()
        .task(id: rep.frames.map { "\($0.key.rawValue)\($0.value.time)" }.sorted().joined()) { await loadImages(rep) }
        .onAppear { note = rep.note }
        .confirmationDialog("Delete this rep?", isPresented: $confirmDelete, titleVisibility: .visible) {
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

    // MARK: Frame detail

    @ViewBuilder private func frameDetail(_ rep: Rep, kind: FrameKind) -> some View {
        if let frame = rep.frames[kind] {
            let metrics = frame.metrics
            let summary = FrameSummary(metrics: metrics)
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                ZStack {
                    if let image = images[kind] {
                        Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
                            .overlay {
                                if let pose = frame.pose { SkeletonOverlay(pose: pose, metrics: metrics) }
                            }
                    } else {
                        Theme.header.aspectRatio(16 / 9, contentMode: .fit)
                        ProgressView().tint(Theme.white)
                    }
                }
                .frame(maxWidth: .infinity)
                .background(Theme.navyDeep)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
                .accessibilityLabel("\(kind.title) frame with detected skeleton")

                Text(Coaching.frameCaption(kind: kind, time: frame.time, gunTime: rep.gunTime, adjusted: frame.adjusted))
                    .textStyle(.small)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = summary.confidenceNote {
                    Label(note, systemImage: "eye.slash").textStyle(.small)
                }

                SectionHeading(title: "What we measured")
                    .padding(.top, Theme.Space.md)
                VStack(spacing: 0) {
                    ForEach(Array(metrics.enumerated()), id: \.element.id) { index, metric in
                        if index > 0 { Rule() }
                        MetricRow(metric: metric)
                    }
                }
                .padding(.horizontal, Theme.Space.lg)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
            }
        } else {
            Text("This rep hasn't been analysed yet. Go back to the video to run the check.")
                .textStyle(.body)
        }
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

/// One of the two scores, set as a big italic numeral. The chosen one gets a bar in its color.
private struct SummaryTile: View {
    let kind: FrameKind
    let metrics: [MetricResult]
    let selected: Bool
    /// Full width, one above the other (largest text sizes).
    var stacked = false
    let action: () -> Void

    var body: some View {
        let summary = FrameSummary(metrics: metrics)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Eyebrow(text: kind.title, dot: Theme.color(for: kind))
                if summary.canAssess {
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text("\(summary.inRange)").font(Theme.Fonts.bigNumber)
                        Text("/\(summary.assessed)").font(Theme.Fonts.numberSuffix).foregroundStyle(Theme.textMuted)
                    }
                    .foregroundStyle(Theme.text)
                    Text("checks look good").textStyle(.small)
                } else {
                    Text("Couldn't measure").font(Theme.Fonts.heading).foregroundStyle(Theme.text)
                        .padding(.vertical, Theme.Space.md)
                }
                // What to do with the number, in plain words.
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow(text: "Next step", color: Theme.color(for: kind))
                    Text(Coaching.nextStep(for: metrics))
                        .font(Theme.Fonts.smallBold)
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, Theme.Space.sm)
                Spacer(minLength: 0)
                Rectangle().fill(selected ? Theme.color(for: kind) : .clear).frame(height: 3).padding(.top, Theme.Space.md)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, stacked || kind == .set ? 0 : Theme.Space.lg)
            .padding(.trailing, !stacked && kind == .set ? Theme.Space.lg : 0)
            .padding(.top, stacked && kind == .clearance ? Theme.Space.lg : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.title): \(summary.canAssess ? "\(summary.inRange) of \(summary.assessed) checks look good" : "unable to assess"). Next step: \(Coaching.nextStep(for: metrics))")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct MetricRow: View {
    let metric: MetricResult

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // The icon sits on the label's baseline, not above it.
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.md) {
                Image(systemName: icon)
                    .foregroundStyle(metric.grade.color)
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: Self.iconWidth)
                    .accessibilityHidden(true)
                Text(metric.label).font(Theme.Fonts.heading).foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Theme.Space.sm)
                if let value = metric.value {
                    Text("\(value)°").font(Theme.Fonts.number).foregroundStyle(Theme.text).monospacedDigit()
                } else {
                    Text("Couldn't measure").font(Theme.Fonts.smallBold).foregroundStyle(Theme.textMuted)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                (Text(statusWord).foregroundColor(metric.grade.color)
                    + Text(" · Coaches aim for \(metric.target)").foregroundColor(Theme.textMuted))
                    .font(Theme.Fonts.smallBold)
                    .fixedSize(horizontal: false, vertical: true)
                if metric.isAssessed || !metric.cue.isEmpty {
                    Text(metric.cue).textStyle(.body).padding(.top, Theme.Space.xs)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.leading, Self.iconWidth + Theme.Space.md)
        }
        .padding(.vertical, Theme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(metric.label), \(metric.value.map { "\($0) degrees" } ?? "couldn't measure"), \(gradeWord). Coaches aim for \(metric.target). \(metric.cue)")
    }

    private static let iconWidth: CGFloat = 22

    /// One plain word for the grade, beside the target.
    private var statusWord: String {
        switch metric.grade {
        case .green: "Looks good"
        case .yellow: "Close"
        case .red: "Needs work"
        case .unknown: "Not measured"
        }
    }

    /// Shape differs by grade so the result doesn't rely on color alone.
    private var icon: String {
        switch metric.grade {
        case .green: "checkmark.circle.fill"
        case .yellow: "minus.circle.fill"
        case .red: "exclamationmark.circle.fill"
        case .unknown: "questionmark.circle"
        }
    }

    private var gradeWord: String {
        switch metric.grade {
        case .green: "in guide range"
        case .yellow: "near guide range"
        case .red: "outside guide range"
        case .unknown: "not measured"
        }
    }
}
