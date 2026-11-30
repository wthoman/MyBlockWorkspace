// Train: the poster screen from the design mockup. Sessions this week (only once there are some),
// "Own the track." over a real athlete photo, then the last set score, the big round "Record a start"
// button and Import. Testers paused on the old home screen, unsure where to tap, so the start
// button is the largest thing in the bottom row and labelled.

import PhotosUI
import SwiftUI

struct TrainView: View {
    let onStart: () -> Void
    let onImported: (UUID) -> Void
    let onHelp: () -> Void
    let onSettings: () -> Void

    @ObservedObject private var store = RepStore.shared
    @ObservedObject private var settingsStore = SettingsStore.shared
    @AppStorage("didSeeWalkthrough") private var didSeeWalkthrough = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var importing = false
    @State private var importError: String?

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let headline = min(w * 0.24, h * 0.11, 112)
            ZStack(alignment: .topLeading) {
                StadiumBackdrop(flares: !HeroPhoto.available)
                if HeroPhoto.available {
                    // Athlete right of centre, as in the mockup, so the headline sits over their legs.
                    // Runs up under the status bar like the mockup; wider than the screen and cropped on
                    // the right, so the athlete sits right of centre.
                    let top = geo.safeAreaInsets.top
                    HeroPhoto()
                        .frame(width: w * 1.3, height: h * 0.9 + top)
                        .frame(width: w, height: h * 0.9 + top, alignment: .leading)
                        .clipped()
                        .offset(y: -top + h * 0.09) // face sits below the focus card
                        .allowsHitTesting(false)
                    // Blend the photo's top edge into the background.
                    LinearGradient(stops: [.init(color: Theme.navyDeep, location: 0), .init(color: Theme.navyDeep, location: 0.3),
                                           .init(color: Theme.navyDeep.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: top + h * 0.2)
                        .offset(y: -top + h * 0.04)
                        .allowsHitTesting(false)
                }
                // Darker on the left and at the bottom so the type always reads over the photo.
                LinearGradient(colors: [Theme.navyDeep.opacity(0.7), Theme.navyDeep.opacity(0.25), .clear],
                               startPoint: .leading, endPoint: UnitPoint(x: 0.75, y: 0.5))
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
                LinearGradient(colors: [.clear, Theme.navyDeep.opacity(0.5), Theme.navyDeep.opacity(0.95)],
                               startPoint: UnitPoint(x: 0.5, y: 0.45), endPoint: .bottom)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)

                // Fills the screen at normal sizes; scrolls when large text needs more room.
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        topBar
                        weekStat.padding(.top, Theme.Space.md)
                        focusCard.padding(.top, Theme.Space.lg)
                        Spacer(minLength: Theme.Space.xl)
                        poster(size: headline)
                        bottomRow(disc: min(112, h * 0.15))
                            .padding(.top, Theme.Space.xl)
                    }
                    .padding(.horizontal, Theme.Space.gutter)
                    .padding(.bottom, Theme.Space.sm)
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
            IconButton(systemName: "questionmark", label: "How a start works", style: .disc, action: onHelp)
            IconButton(systemName: "slider.horizontal.3", label: "Settings", style: .disc, action: onSettings)
                .padding(.trailing, -6)
        }
    }

    /// Progress toward the weekly goal, once there's at least one session this week. A big "0" on the
    /// first visit just reads as a scold, so until then it only states the goal.
    private var weekStat: some View {
        let count = RepStats.sessionsThisWeek(store.reps)
        let goal = settingsStore.settings.weeklyGoal
        return HStack(spacing: Theme.Space.md) {
            if count > 0 {
                ZStack {
                    Circle().stroke(Theme.white.opacity(0.18), lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: min(1, CGFloat(count) / CGFloat(goal)))
                        .stroke(Theme.orange, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(count)")
                        .font(Theme.Fonts.displayFixed(20))
                        .foregroundStyle(Theme.white)
                }
                .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(count >= goal ? "Weekly goal reached" : "\(count) of \(goal) sessions this week")
                        .font(Theme.Fonts.heading).foregroundStyle(Theme.white)
                    Text(count >= goal ? "\(count) sessions so far. Nice work." : "Goal: \(goal) a week")
                        .font(Theme.Fonts.small).foregroundStyle(Theme.onDarkMuted)
                }
            } else {
                Text("Goal: \(goal) session\(goal == 1 ? "" : "s") this week")
                    .font(Theme.Fonts.label).foregroundStyle(Theme.onDark)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The cue from the latest checked start, so the next one has a purpose. Opens that feedback.
    @ViewBuilder private var focusCard: some View {
        if let rep = RepStats.latestChecked(store.reps) {
            let cue = Coaching.mainCue(set: rep.frames[.set]?.metrics, clearance: rep.frames[.clearance]?.metrics)
            Button { onImported(rep.id) } label: {
                HStack(alignment: .top, spacing: Theme.Space.md) {
                    Image(systemName: "scope")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.orange)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Focus for your next start")
                            .font(Theme.Fonts.smallBold).foregroundStyle(Theme.onDarkMuted)
                        Text(cue.kind == nil ? cue.text : Coaching.action(from: cue.text))
                            .font(Theme.Fonts.heading).foregroundStyle(Theme.white)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.onDarkMuted)
                        .padding(.top, 2)
                }
                .padding(Theme.Space.lg)
                .background(.ultraThinMaterial.opacity(0.9), in: RoundedRectangle(cornerRadius: Theme.Radius.card))
                .environment(\.colorScheme, .dark)
                .frame(maxWidth: 360, alignment: .leading)
            }
            .buttonStyle(PressFade())
            .accessibilityHint("Opens the feedback it came from")
        }
    }

    /// "Own the / track." on two lines.
    private func poster(size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: -size * 0.18) {
            Text("Own the").foregroundStyle(Theme.white)
            Text("track.").foregroundStyle(Theme.orange)
        }
        .font(Theme.Fonts.displayFixed(size))
        .shadow(color: Theme.navyDeep.opacity(0.5), radius: 8, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Own the track.")
        .accessibilityAddTraits(.isHeader)
    }

    private func bottomRow(disc: CGFloat) -> some View {
        // Last set, the button and Import all sit on the button's centre line (not the centre of
        // button + label), so the three line up.
        HStack(alignment: .discCenter, spacing: Theme.Space.sm) {
            lastSet
                .alignmentGuide(.discCenter) { $0[VerticalAlignment.center] }
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onStart) {
                VStack(spacing: Theme.Space.sm) {
                    RecordDisc(size: disc)
                        .alignmentGuide(.discCenter) { $0[VerticalAlignment.center] }
                    Text("Record a start")
                        .font(Theme.Fonts.displayFixed(20, weight: .extraBold))
                        .foregroundStyle(Theme.white)
                        .fixedSize()
                }
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Record a start")
            .accessibilityHint(didSeeWalkthrough ? "Opens the camera." : "Shows a short walkthrough, then opens the camera.")

            importButton.frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var lastSet: some View {
        let summary = RepStats.latestChecked(store.reps).map { RepStats.summary($0, .set) }
        return VStack(alignment: .leading, spacing: 0) {
            Eyebrow(text: "Last set", color: Theme.onDarkMuted)
            if let summary, summary.canAssess {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(summary.inRange)").font(Theme.Fonts.displayFixed(40))
                    Text("/\(summary.assessed)").font(Theme.Fonts.displayFixed(22, weight: .extraBold))
                        .foregroundStyle(Theme.orange)
                }
                .foregroundStyle(Theme.white)
                Text("in guide range").font(Theme.Fonts.small).foregroundStyle(Theme.onDarkMuted)
            } else {
                Text("–").font(Theme.Fonts.displayFixed(40)).foregroundStyle(Theme.white)
                Text(didSeeWalkthrough ? "No checked starts yet" : "Tap Start for a quick how-to")
                    .font(Theme.Fonts.small).foregroundStyle(Theme.onDarkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var importButton: some View {
        PhotosPicker(selection: $pickerItem, matching: .videos, preferredItemEncoding: .current) {
            VStack(spacing: 6) {
                Group {
                    if importing {
                        ProgressView().tint(Theme.white)
                    } else {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 17, weight: .semibold))
                    }
                }
                .foregroundStyle(Theme.white)
                .frame(width: 48, height: 48)
                .overlay(Circle().strokeBorder(Theme.white.opacity(0.4), lineWidth: 1.5))
                .alignmentGuide(.discCenter) { $0[VerticalAlignment.center] }
                Eyebrow(text: "Import", color: Theme.onDarkMuted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .disabled(importing)
        .accessibilityLabel(importing ? "Opening video" : "Check a video from Photos")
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

extension VerticalAlignment {
    /// The centre line of the round start button, shared by the items beside it.
    private enum DiscCenter: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat { d[VerticalAlignment.center] }
    }
    static let discCenter = VerticalAlignment(DiscCenter.self)
}
