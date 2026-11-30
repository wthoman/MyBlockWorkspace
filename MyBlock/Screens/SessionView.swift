// The start screen: camera preview, a visible camera switch, an optional tap on the athlete's
// blocks (so tracking ignores people behind them), one Start button, then large tone-led start
// states. The athlete is away from the phone once the countdown runs, so everything they need is
// heard; the screen only backs it up. When the rep is saved, feedback opens straight away.

import AVFoundation
import SwiftUI

struct SessionView: View {
    let sessionID: UUID
    /// "Try again": start the countdown as soon as the camera is ready.
    let autoStart: Bool
    let onFinished: (UUID) -> Void
    let onExit: () -> Void

    @StateObject private var camera: CameraController
    @StateObject private var sequence: StartSequence
    @ObservedObject private var settingsStore = SettingsStore.shared
    @ObservedObject private var soundTest = SoundTest.shared
    @State private var auth = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var lastRepID: UUID?
    @State private var didAutoStart = false
    @State private var showGuide = false
    @State private var showSettings = false
    @State private var showBlocks = false
    @State private var alert: String?
    /// Where the athlete tapped their blocks: on screen (for the marker) and in the video frame.
    @State private var tapMarker: CGPoint?
    @State private var subjectHint: SubjectPoint?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(sessionID: UUID, autoStart: Bool, onFinished: @escaping (UUID) -> Void, onExit: @escaping () -> Void) {
        self.sessionID = sessionID
        self.autoStart = autoStart
        self.onFinished = onFinished
        self.onExit = onExit
        let camera = CameraController()
        _camera = StateObject(wrappedValue: camera)
        _sequence = StateObject(wrappedValue: StartSequence(audio: CuePlayer.shared, recorder: camera))
    }

    private var settings: StartSettings { settingsStore.settings }

    var body: some View {
        Group {
            if auth == .authorized {
                cameraScreen
            } else {
                PermissionScreen(auth: $auth, onBack: onExit)
            }
        }
        // Keep the screen on while the camera screen is up so it can't lock mid-rep.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            sequence.cancel()
            camera.stop()
        }
    }

    // MARK: Camera screen

    private var cameraScreen: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPreview(camera: camera).ignoresSafeArea()
                .overlay {
                    // Tap the blocks before starting so pose tracking stays on the athlete.
                    ZStack(alignment: .topLeading) {
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture(coordinateSpace: .local) { point in
                                guard sequence.phase == .idle, let hint = camera.subjectPoint(fromPreviewPoint: point) else { return }
                                tapMarker = point
                                subjectHint = hint
                            }
                        if let tapMarker, sequence.phase == .idle {
                            SubjectMarker().position(tapMarker).allowsHitTesting(false)
                        }
                    }
                    .ignoresSafeArea()
                }
                .accessibilityLabel("Camera preview")
                .accessibilityHint("Tap where your blocks are so MyBlock tracks you.")

            if settings.largeCues || !isActiveStage {
                StageOverlay(phase: sequence.phase, repIndex: sequence.repIndex, repTotal: sequence.repTotal,
                             prepTotal: Int(settings.prepSeconds.rounded()))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: sequence.phase)
            } else {
                VStack {
                    CompactStage(phase: sequence.phase)
                    Spacer()
                }
                .padding(.top, 72)
            }

            VStack(spacing: Theme.Space.md) {
                topBar
                Spacer()
                bottomControls
            }
            .padding(.horizontal, Theme.Space.gutter).padding(.vertical, Theme.Space.md)
        }
        .onAppear { camera.start() }
        .onChange(of: camera.position) { _, _ in
            // A different camera sees a different picture.
            tapMarker = nil
            subjectHint = nil
        }
        .sensoryFeedback(.start, trigger: sequence.isRunning) { _, running in running }
        .onChange(of: camera.isReady) { _, ready in
            if ready, autoStart, !didAutoStart {
                didAutoStart = true
                start()
            }
        }
        .onChange(of: camera.problem) { _, problem in
            guard let problem else { return }
            camera.problem = nil
            if sequence.isRunning { sequence.abort(reason: problem) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background, sequence.isRunning {
                sequence.abort(reason: "MyBlock was closed during the start.")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began, sequence.isRunning else { return }
            sequence.abort(reason: "A call or alert interrupted the start commands.")
        }
        .sheet(isPresented: $showGuide) { SetupGuideSheet() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showBlocks) { BlockSetupSheet() }
        .alert("Can't start", isPresented: Binding(isPresent: $alert)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alert ?? "")
        }
    }

    /// True from the countdown until the rep is saved.
    private var isActiveStage: Bool { sequence.isRunning }

    private var topBar: some View {
        HStack(spacing: Theme.Space.sm) {
            if !sequence.isRunning {
                IconButton(systemName: "chevron.left", label: "Back", style: .overlay, action: onExit)
                Spacer()
                IconButton(systemName: soundTest.isPlaying ? "speaker.wave.3.fill" : "speaker.wave.2.fill",
                           label: "Hear a start at the current volume", style: .overlay) {
                    soundTest.play(startSound: settings.startSound)
                }
                .disabled(soundTest.isPlaying)
                IconButton(systemName: "questionmark", label: "How a start works", style: .overlay) { showGuide = true }
                IconButton(systemName: "slider.horizontal.3", label: "Start settings", style: .overlay) { showSettings = true }
            } else {
                Spacer()
            }
        }
    }

    @ViewBuilder private var bottomControls: some View {
        switch sequence.phase {
        case .idle:
            VStack(spacing: Theme.Space.md) {
                setupChips
                Button { start() } label: {
                    VStack(spacing: Theme.Space.sm) {
                        RecordDisc(size: 96)
                        Text(camera.isReady ? "Start" : "Starting camera…")
                            .font(Theme.Fonts.displayFixed(17, weight: .extraBold))
                            .foregroundStyle(Theme.white)
                            .shadow(color: .black.opacity(0.5), radius: 3)
                    }
                }
                .buttonStyle(PressStyle())
                .disabled(!camera.isReady || soundTest.isPlaying)
                .accessibilityLabel(camera.isReady ? "Start" : "Starting camera")
            }
            .frame(maxWidth: 480)
        case .complete:
            EmptyView()
        case .failed:
            VStack(spacing: Theme.Space.sm) {
                MBButton(label: "Try again") { start() }
                if let lastRepID {
                    MBButton(label: "See feedback for the saved start", variant: .secondary) { onFinished(lastRepID) }
                }
                MBButton(label: "Back", variant: .onDark, compact: true, action: onExit)
            }
            .frame(maxWidth: 480)
        case .saving:
            EmptyView()
        default:
            MBButton(label: "Cancel", variant: .onDark) { sequence.cancel() }
                .frame(maxWidth: 480)
                .accessibilityHint("Stops this start without saving it")
        }
    }

    /// Camera switch (always visible and labelled) and the tap-your-blocks prompt.
    private var setupChips: some View {
        VStack(spacing: Theme.Space.sm) {
            // Side by side when they fit, stacked on narrow phones; labels never wrap mid-word.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.sm) { cameraChip; blocksChip }
                VStack(spacing: Theme.Space.sm) { cameraChip; blocksChip }
            }

            Text(cameraNote)
                .font(Theme.Fonts.small)
                .foregroundStyle(Theme.onDark)
                .multilineTextAlignment(.center)
                .shadow(color: .black.opacity(0.6), radius: 3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: Theme.Space.sm) {
                Image(systemName: subjectHint == nil ? "hand.tap.fill" : "scope")
                    .foregroundStyle(Theme.orange)
                Text(subjectHint == nil ? "Tap your blocks on screen so MyBlock tracks you" : "Tracking the athlete at your blocks")
                    .font(Theme.Fonts.smallBold)
                    .foregroundStyle(Theme.white)
                if subjectHint != nil {
                    Button("Clear") {
                        tapMarker = nil
                        subjectHint = nil
                    }
                    .font(Theme.Fonts.smallBold)
                    .foregroundStyle(Theme.orange)
                }
            }
            .padding(.horizontal, Theme.Space.md)
            .frame(minHeight: 36)
            .background(Capsule().fill(Theme.navyDeep.opacity(0.7)))
        }
    }

    private var cameraChip: some View {
        Button { camera.flip() } label: {
            HStack(spacing: Theme.Space.sm) {
                Image(systemName: "arrow.triangle.2.circlepath.camera").font(.system(size: 15, weight: .semibold))
                Text(camera.position == .back ? "Rear camera" : "Front camera").font(Theme.Fonts.textButton).fixedSize()
                Text("·").foregroundStyle(Theme.onDarkMuted)
                Text("Switch").font(Theme.Fonts.textButton).foregroundStyle(Theme.orange).fixedSize()
            }
            .foregroundStyle(Theme.white)
            .padding(.horizontal, Theme.Space.lg)
            .frame(minHeight: 44)
            .background(Capsule().fill(Theme.navyDeep.opacity(0.85)))
            .contentShape(Capsule())
        }
        .buttonStyle(PressFade())
        .accessibilityLabel("Using the \(camera.position == .back ? "rear" : "front") camera. Switch camera.")
    }

    private var blocksChip: some View {
        Button { showBlocks = true } label: {
            HStack(spacing: Theme.Space.sm) {
                Image(systemName: "slider.horizontal.below.rectangle").font(.system(size: 14, weight: .semibold))
                Text("Blocks \(settings.blocks.short)").font(Theme.Fonts.textButton).fixedSize()
            }
            .foregroundStyle(Theme.white)
            .padding(.horizontal, Theme.Space.lg)
            .frame(minHeight: 44)
            .background(Capsule().fill(Theme.navyDeep.opacity(0.85)))
            .contentShape(Capsule())
        }
        .buttonStyle(PressFade())
        .accessibilityLabel("Block setup: front \(BlockSetup.format(settings.blocks.front)), rear \(BlockSetup.format(settings.blocks.rear)) foot lengths. Edit.")
    }

    private var cameraNote: String {
        camera.position == .back
            ? "The screen will face away from you, so listen for the tones."
            : "Front camera: you can watch the screen, but the rear camera films your start better."
    }

    private func start() {
        guard !sequence.isRunning else { return }
        guard RepStore.hasSpaceForRecording() else {
            alert = RepStore.StoreError.lowStorage.errorDescription
            return
        }
        guard camera.isReady else {
            alert = "The camera isn't ready yet."
            return
        }
        soundTest.stop()
        let sessionID = sessionID
        let hint = subjectHint
        let blocks = settings.blocks
        sequence.start(settings: settings, onRecorded: { recorded in
            var rep = try RepStore.shared.add(
                videoAt: recorded.url, sessionID: sessionID, origin: .recorded, gunTime: recorded.gunTime,
                gunTimeUncertainty: recorded.gunTimeUncertainty, holdSeconds: recorded.holdSeconds
            )
            rep.subjectHint = hint
            rep.blockSetup = blocks
            try? RepStore.shared.update(rep)
            lastRepID = rep.id
            // Start the form check now, so feedback is (nearly) ready when it opens.
            let id = rep.id
            Task { try? await RepAnalysis.analyzeMissing(id) }
        }, onFinished: {
            guard let id = lastRepID else { return }
            // Let "Recording complete" show briefly, then the review is waiting when the athlete returns.
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                onFinished(id)
            }
        })
    }
}

// MARK: - Stage display

/// Full-screen start state in poster colors. The words carry the meaning; color supports it.
private struct StageOverlay: View {
    let phase: StartSequence.Phase
    let repIndex: Int
    let repTotal: Int
    /// Length of the get-ready countdown, for its progress ring.
    var prepTotal = 7

    var body: some View {
        GeometryReader { geo in
            let big = min(geo.size.width, geo.size.height) * 0.2
            ZStack {
                if let tint { tint.ignoresSafeArea() }
                VStack(spacing: Theme.Space.md) {
                    if repTotal > 1, phase != .idle {
                        Text("Start \(repIndex) of \(repTotal)")
                            .font(Theme.Fonts.smallBold)
                            .foregroundStyle(ink.opacity(0.85))
                    }
                    content(big: big)
                }
                .padding(Theme.Space.xl)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private var tint: Color? {
        switch phase {
        case .idle: nil
        case .preparing, .resting: Theme.Stage.ready
        case .marks: Theme.Stage.marks
        case .set: Theme.Stage.set
        case .go, .saving: Theme.Stage.go
        case .complete: Theme.Stage.done
        case .failed: Theme.Stage.failed
        }
    }

    /// Navy on the near-white "set" screen, white everywhere else.
    private var ink: Color { phase == .set ? Theme.navy : Theme.white }

    @ViewBuilder private func content(big: CGFloat) -> some View {
        switch phase {
        case .idle:
            EmptyView()
        case let .preparing(remaining):
            // Testers took the old countdown for the start itself, so it says what it is and what's next.
            stageTitle("Walk to your blocks", size: big * 0.48)
            ZStack {
                Circle().stroke(Theme.white.opacity(0.15), lineWidth: big * 0.07)
                Circle()
                    .trim(from: 0, to: CGFloat(remaining) / CGFloat(max(1, prepTotal)))
                    .stroke(Theme.orange, style: StrokeStyle(lineWidth: big * 0.07, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: remaining)
                countdown(remaining, size: big * 1.25)
            }
            .frame(width: big * 2.1, height: big * 2.1)
            caption("This is not the start")
            Text("Next: two rising notes (marks), one note (set), then the gun")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.onDarkMuted)
                .multilineTextAlignment(.center)
        case let .resting(remaining):
            stageTitle("Rest", size: big * 0.42)
            countdown(remaining, size: big * 1.6)
            caption("The next one begins by itself")
        case .marks:
            stageTitle("On your\nmarks", size: big * 0.62)
        case .set:
            stageTitle("Set", size: big * 1.2)
        case .go:
            stageTitle("Go", size: big * 1.4)
        case .saving:
            stageTitle("Go", size: big * 1.4)
            caption("Saving…")
        case .complete:
            Image(systemName: "checkmark")
                .font(.system(size: big * 0.4, weight: .heavy))
                .foregroundStyle(Theme.navy)
                .frame(width: big * 0.8, height: big * 0.8)
                .background(Circle().fill(Theme.white))
                .accessibilityHidden(true)
            stageTitle("Done", size: big * 0.6)
            caption("Opening your feedback…")
        case let .failed(message):
            Image(systemName: "xmark")
                .font(.system(size: big * 0.32, weight: .heavy))
                .foregroundStyle(Theme.white)
                .frame(width: big * 0.7, height: big * 0.7)
                .background(Circle().fill(Theme.orange))
                .accessibilityHidden(true)
            stageTitle("Stopped", size: big * 0.5)
            Text(message)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
    }

    private func countdown(_ value: Int, size: CGFloat) -> some View {
        Text("\(value)")
            .font(Theme.Fonts.displayFixed(size))
            .monospacedDigit()
            .foregroundStyle(Theme.orange)
            .contentTransition(.numericText(countsDown: true))
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(Theme.Fonts.heading).foregroundStyle(ink)
    }

    private func stageTitle(_ text: String, size: CGFloat) -> some View {
        Text(text)
            .font(Theme.Fonts.displayFixed(size))
            .foregroundStyle(ink)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.4)
            .accessibilityLabel(text.replacingOccurrences(of: "\n", with: " "))
    }
}

/// Ring drawn where the athlete tapped their blocks.
private struct SubjectMarker: View {
    var body: some View {
        ZStack {
            Circle().strokeBorder(Theme.orange, lineWidth: 3)
            Circle().fill(Theme.orange.opacity(0.2))
            Circle().fill(Theme.orange).frame(width: 8, height: 8)
        }
        .frame(width: 64, height: 64)
        .shadow(color: .black.opacity(0.4), radius: 4)
        .accessibilityHidden(true)
    }
}

/// Small status strip used when big screen cues are turned off in settings.
private struct CompactStage: View {
    let phase: StartSequence.Phase

    var body: some View {
        if let text {
            Text(text)
                .font(Theme.Fonts.sectionTitle)
                .foregroundStyle(Theme.white)
                .padding(.horizontal, Theme.Space.lg)
                .padding(.vertical, Theme.Space.sm)
                .background(Theme.navyDeep.opacity(0.88), in: Capsule())
        }
    }

    private var text: String? {
        switch phase {
        case let .preparing(r): "Walk to your blocks · \(r)"
        case let .resting(r): "Rest · \(r)"
        case .marks: "On your marks"
        case .set: "Set"
        case .go: "Go"
        case .saving: "Saving…"
        default: nil
        }
    }
}

// MARK: - Permission

/// Explains camera access before asking for it, and routes to Settings if it was denied.
private struct PermissionScreen: View {
    @Binding var auth: AVAuthorizationStatus
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Image(systemName: "camera")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.white)
                .frame(width: 56, height: 56)
                .background(Circle().fill(Theme.orange))
                .accessibilityHidden(true)
            TwoToneTitle(lead: auth == .notDetermined ? "Record your" : "Camera",
                         accent: auth == .notDetermined ? "starts." : "is off.")
                .fixedSize(horizontal: false, vertical: true)
            Text(auth == .notDetermined
                 ? "MyBlock films each start so it can check your set position and block clearance. Video only, no sound. Everything stays on this iPhone."
                 : "MyBlock needs the camera to record your starts. Turn on Camera for MyBlock in Settings.")
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.onDarkMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, Theme.Space.lg)
            if auth == .notDetermined {
                MBButton(label: "Continue") {
                    Task {
                        _ = await AVCaptureDevice.requestAccess(for: .video)
                        auth = AVCaptureDevice.authorizationStatus(for: .video)
                    }
                }
            } else {
                MBButton(label: "Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }
            MBButton(label: "Back", variant: .onDark, action: onBack)
        }
        .padding(Theme.Space.gutter)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(StadiumBackdrop())
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            auth = AVCaptureDevice.authorizationStatus(for: .video)
        }
    }
}
