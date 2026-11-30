// Start tab. Testers paused scanning the old home screen, unsure where to tap, so this screen
// has one obvious action: a big, labelled "Start a rep" button. Stats sit small at the top and
// the headline is the only decoration.

import PhotosUI
import SwiftUI

struct TrainView: View {
    let onStart: () -> Void
    let onImported: (UUID) -> Void
    let onHelp: () -> Void
    let onSettings: () -> Void

    @ObservedObject private var store = RepStore.shared
    @AppStorage("didSeeWalkthrough") private var didSeeWalkthrough = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var importing = false
    @State private var importError: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let headline = min(w * 0.3, h * 0.13, 130)
            ZStack(alignment: .topLeading) {
                StadiumBackdrop()

                // Fills the screen at normal sizes; scrolls when large text needs more room.
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        topBar
                        stats.padding(.top, Theme.Space.sm)
                        Spacer(minLength: Theme.Space.md)
                        tagline
                        poster(size: headline)
                            .padding(.top, Theme.Space.xs)
                        startButton.padding(.top, Theme.Space.xl)
                        importLink.padding(.top, Theme.Space.xs)
                    }
                    .padding(.horizontal, Theme.Space.gutter)
                    .padding(.bottom, Theme.Space.md)
                    .frame(maxWidth: 600, minHeight: h, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            importVideo(item)
        }
        .alert("Could not open the video", isPresented: Binding(isPresent: $importError)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
    }

    private var topBar: some View {
        HStack(spacing: 0) {
            Wordmark()
            Spacer()
            IconButton(systemName: "questionmark", label: "How a rep works", style: .disc, action: onHelp)
            IconButton(systemName: "slider.horizontal.3", label: "Settings", style: .disc, action: onSettings)
                .padding(.trailing, -6)
        }
    }

    /// Sessions this week and the last set score, side by side and small.
    private var stats: some View {
        let count = RepStats.sessionsThisWeek(store.reps)
        let last = RepStats.latestChecked(store.reps).map { RepStats.summary($0, .set) }
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.md))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Space.xl))
        return layout {
            stat(value: String(format: "%02d", count), suffix: nil,
                 label: count == 1 ? "Session this week" : "Sessions this week")
                .accessibilityLabel("\(count) \(count == 1 ? "session" : "sessions") this week")
            if let last, last.canAssess {
                stat(value: "\(last.inRange)", suffix: "/\(last.assessed)", label: "Last set position")
                    .accessibilityLabel("Last set position: \(last.inRange) of \(last.assessed) checks look good")
            }
            Spacer(minLength: 0)
        }
    }

    private func stat(value: String, suffix: String?, label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value).font(Theme.Fonts.displayFixed(44)).monospacedDigit()
                if let suffix {
                    Text(suffix).font(Theme.Fonts.displayFixed(24, weight: .extraBold)).foregroundStyle(Theme.onDarkMuted)
                }
            }
            .foregroundStyle(Theme.white)
            Eyebrow(text: label, color: Theme.onDarkMuted)
        }
        .accessibilityElement(children: .ignore)
    }

    private var tagline: some View {
        HStack(spacing: Theme.Space.sm) {
            Rectangle().fill(Theme.orange).frame(width: 18, height: 2)
            Eyebrow(text: "Every day is progress", color: Theme.orange)
        }
        .accessibilityHidden(true)
    }

    /// OWN / THE / TRACK. stacked tight.
    private func poster(size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: -size * 0.2) {
            Text("OWN").foregroundStyle(Theme.white)
            Text("THE").foregroundStyle(Theme.white)
            Text("TRACK.").foregroundStyle(Theme.orange)
        }
        .font(Theme.Fonts.displayFixed(size))
        .shadow(color: Theme.navyDeep.opacity(0.5), radius: 8, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Own the track.")
        .accessibilityAddTraits(.isHeader)
    }

    /// The one main action.
    private var startButton: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Button(action: onStart) {
                HStack(spacing: Theme.Space.md) {
                    ZStack {
                        Circle().strokeBorder(Theme.white, lineWidth: 2.5)
                        Circle().fill(Theme.white).padding(7)
                    }
                    .frame(width: 30, height: 30)
                    Text("START A REP")
                        .font(Theme.Fonts.displayFixed(28))
                        .tracking(0.5)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right").font(.system(size: 20, weight: .bold))
                }
                .foregroundStyle(Theme.white)
                .padding(.horizontal, Theme.Space.xl)
                .frame(maxWidth: .infinity, minHeight: 72)
                .background(Capsule().fill(Theme.orange))
                .shadow(color: Theme.orange.opacity(0.45), radius: 18, y: 6)
                .contentShape(Capsule())
            }
            .buttonStyle(PressScale())
            .accessibilityLabel("Start a rep")
            .accessibilityHint(didSeeWalkthrough ? "Opens the camera." : "Shows a short walkthrough, then opens the camera.")

            Text(didSeeWalkthrough
                 ? "Opens the camera. Prop up your phone, tap Start, and walk to your blocks."
                 : "New here? A quick 4-step walkthrough shows you how it works first.")
                .font(Theme.Fonts.small)
                .foregroundStyle(Theme.onDarkMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Space.sm)
        }
    }

    private var importLink: some View {
        PhotosPicker(selection: $pickerItem, matching: .videos, preferredItemEncoding: .current) {
            HStack(spacing: 6) {
                if importing { ProgressView().tint(Theme.white).controlSize(.small) }
                Text(importing ? "Opening video…" : "Or check a video from Photos")
                    .font(Theme.Fonts.textButton)
                    .underline()
            }
            .foregroundStyle(Theme.onDarkMuted)
            .frame(minHeight: Theme.minTouch)
            .padding(.horizontal, Theme.Space.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .disabled(importing)
    }

    private func importVideo(_ item: PhotosPickerItem) {
        importing = true
        Task {
            defer {
                importing = false
                pickerItem = nil
            }
            do {
                guard let movie = try await item.loadTransferable(type: PickedMovie.self) else {
                    throw CocoaError(.fileReadUnknown)
                }
                let rep = try store.add(videoAt: movie.url, sessionID: UUID(), origin: .imported, gunTime: nil,
                                        gunTimeUncertainty: nil, holdSeconds: nil)
                onImported(rep.id)
            } catch {
                importError = error.localizedDescription
            }
        }
    }
}

/// Slight shrink while pressed, for big tappable shapes.
struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
