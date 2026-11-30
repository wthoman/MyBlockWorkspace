import SwiftUI

@main
struct MyBlockApp: App {
    init() {
        // Before any view reads a font from Theme.
        FontRegistry.registerBundledFonts()
        // Renders "On your marks" / "Set" once in the background so they're ready by the first start.
        VoiceCues.prepare()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // Every screen has a dark top, so the window is dark (light status bar text).
                // Light pages pin their own controls back to light with `.lightPage()`.
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}

/// The app is a short linear flow, so screens are switched with plain state:
///   home (Start / Reps tabs) -> session (record a start) -> results (feedback)
/// The video screen (watch, adjust frames) is an optional side trip from results.
enum Route: Hashable {
    case home
    /// `autoStart` is used by "Try again": the countdown begins as soon as the camera is ready.
    case session(sessionID: UUID, autoStart: Bool)
    case review(UUID)
    case results(UUID)
}

struct RootView: View {
    @State private var route: Route = .home
    @State private var homeTab: HomeTab = .train
    /// The four-step walkthrough is shown before the first rep (not at launch), so it's fresh
    /// in mind when the athlete walks to the blocks.
    @AppStorage("didSeeWalkthrough") private var didSeeWalkthrough = false
    @State private var showWalkthrough = false
    @ObservedObject private var store = RepStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Screens fade and rise slightly into place; Reduce Motion keeps only the fade.
    private var screenTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 18)), removal: .opacity)
    }

    var body: some View {
        ZStack {
            Theme.navyDeep.ignoresSafeArea()
            Group {
            switch route {
            case .home:
                HomeView(
                    tab: $homeTab,
                    onStart: startRep,
                    onOpen: { route = .results($0) }
                )
            case let .session(sessionID, autoStart):
                SessionView(
                    sessionID: sessionID,
                    autoStart: autoStart,
                    onFinished: { route = .results($0) },
                    onExit: { route = .home }
                )
                .id(route)
            case let .review(id):
                if store.rep(id) != nil {
                    ReviewView(
                        repID: id,
                        onResults: { route = .results($0) },
                        onTryAgain: { route = .session(sessionID: $0, autoStart: true) }
                    )
                    .id(id)
                } else {
                    Color.clear.onAppear { route = .home }
                }
            case let .results(id):
                ResultsView(
                    repID: id,
                    onReview: { route = .review(id) },
                    onTryAgain: { route = .session(sessionID: $0, autoStart: true) },
                    onHome: { route = .home }
                )
                .id(id)
            }
            }
            .transition(screenTransition)
        }
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : 0.3), value: route)
        #if DEBUG
        // Screenshot/debug helper: `-debugOpenRep <uuid> [-debugReview YES]` opens a saved rep,
        // `-debugWalkthrough YES` shows the walkthrough.
        .onAppear {
            let defaults = UserDefaults.standard
            if let raw = defaults.string(forKey: "debugOpenRep"), let id = UUID(uuidString: raw) {
                route = defaults.bool(forKey: "debugReview") ? .review(id) : .results(id)
            }
            if defaults.bool(forKey: "debugWalkthrough") { showWalkthrough = true }
            if defaults.bool(forKey: "debugSession") { route = .session(sessionID: UUID(), autoStart: false) }
        }
        #endif
        .fullScreenCover(isPresented: $showWalkthrough) {
            WalkthroughView(
                finishLabel: "Start my first rep",
                onFinish: {
                    didSeeWalkthrough = true
                    showWalkthrough = false
                    route = .session(sessionID: UUID(), autoStart: false)
                },
                onSkip: {
                    didSeeWalkthrough = true
                    showWalkthrough = false
                    route = .session(sessionID: UUID(), autoStart: false)
                }
            )
        }
    }

    private func startRep() {
        if didSeeWalkthrough {
            route = .session(sessionID: UUID(), autoStart: false)
        } else {
            showWalkthrough = true
        }
    }
}
