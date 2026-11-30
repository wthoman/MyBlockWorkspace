import SwiftUI

@main
struct MyBlockApp: App {
    init() {
        // Before any view reads a font from Theme.
        FontRegistry.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup {
            // RootView picks the color scheme per screen (navy tops: dark, for light status bar text).
            // Light pages pin their own controls back to light with `.lightPage()`.
            RootView()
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
                    .edgeSwipeBack { route = .results(id) }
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
                .edgeSwipeBack { route = .home }
                .id(id)
            }
            }
            .transition(screenTransition)
        }
        .animation(.easeInOut(duration: reduceMotion ? 0.15 : 0.3), value: route)
        // Feedback has a white top bar (as in the mockup), so its status bar text is dark; elsewhere the
        // tops are navy and it's light.
        .preferredColorScheme(isLightTop ? .light : .dark)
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
            if defaults.bool(forKey: "debugAddSample"), let rep = try? SampleStart.add() { route = .results(rep.id) }
        }
        #endif
        .fullScreenCover(isPresented: $showWalkthrough) {
            WalkthroughView(
                finishLabel: "Record my first start",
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

    private var isLightTop: Bool {
        if case .results = route { return true }
        return false
    }

    private func startRep() {
        if didSeeWalkthrough {
            route = .session(sessionID: UUID(), autoStart: false)
        } else {
            showWalkthrough = true
        }
    }
}
