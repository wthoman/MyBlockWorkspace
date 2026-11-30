// Home is two tabs: Train (the poster with the big START A REP button) and Reps (the log). The tab bar is dark on both.

import SwiftUI
import UniformTypeIdentifiers

enum HomeTab: Hashable { case train, reps }

struct HomeView: View {
    @Binding var tab: HomeTab
    let onStart: () -> Void
    let onOpen: (UUID) -> Void

    @State private var showSettings = false
    @State private var showGuide = false
    @State private var showBlocks = false

    var body: some View {
        VStack(spacing: 0) {
            // Swipe sideways anywhere on the page to move between Train and Reps; the tab bar follows.
            TabView(selection: $tab) {
                TrainView(onStart: onStart, onImported: onOpen,
                          onHelp: { showGuide = true }, onSettings: { showSettings = true })
                    .tag(HomeTab.train)
                RepsView(onOpen: onOpen, onStart: onStart, onSettings: { showSettings = true })
                    .tag(HomeTab.reps)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea(edges: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HomeTabBar(selection: $tab)
        }
        .background(Theme.navyDeep.ignoresSafeArea())
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showGuide) { SetupGuideSheet() }
        .sheet(isPresented: $showBlocks) { BlockSetupSheet() }
        #if DEBUG
        .onAppear {
            switch UserDefaults.standard.string(forKey: "debugSheet") {
            case "settings": showSettings = true
            case "guide": showGuide = true
            case "blocks": showBlocks = true
            case "reps", "history": tab = .reps
            default: break
            }
        }
        #endif
    }
}

/// Two items; the chosen one is an orange pill.
private struct HomeTabBar: View {
    @Binding var selection: HomeTab

    var body: some View {
        HStack(spacing: Theme.Space.md) {
            item(.train, "Train", icon: "smallcircle.filled.circle")
            item(.reps, "Starts", icon: "list.bullet")
        }
        .padding(.horizontal, Theme.Space.gutter)
        .padding(.top, Theme.Space.sm)
        .padding(.bottom, Theme.Space.xs)
        .background(Theme.tabBar.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rule(color: .white.opacity(0.06)) }
    }

    private func item(_ tab: HomeTab, _ title: String, icon: String) -> some View {
        let selected = selection == tab
        return Button {
            withAnimation(.easeInOut(duration: 0.25)) { selection = tab }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
                Text(title).font(Theme.Fonts.textButton)
            }
            .foregroundStyle(selected ? Theme.white : Theme.onDarkMuted)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background { if selected { Capsule().fill(Theme.orange) } }
            .contentShape(Capsule())
        }
        .buttonStyle(PressFade())
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Stats shared by Train and Reps

enum RepStats {
    /// Distinct practice sessions since the start of this week.
    static func sessionsThisWeek(_ reps: [Rep], now: Date = Date(), calendar: Calendar = .current) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return Set(reps.filter { !$0.isSample && week.contains($0.date) }.map(\.sessionID)).count
    }

    static func sessionCount(_ reps: [Rep]) -> Int { Set(reps.map(\.sessionID)).count }

    /// Newest first, as stored.
    static func latestChecked(_ reps: [Rep]) -> Rep? { reps.first(where: \.isAnalyzed) }

    /// The last `limit` checked reps, oldest first (for left-to-right charts).
    static func recentChecked(_ reps: [Rep], limit: Int = 8) -> [Rep] {
        Array(reps.filter(\.isAnalyzed).prefix(limit).reversed())
    }

    /// Starts recorded since the start of this week.
    static func startsThisWeek(_ reps: [Rep], now: Date = Date(), calendar: Calendar = .current) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return reps.filter { !$0.isSample && week.contains($0.date) }.count
    }

    /// The best set-position score so far (most in range, then fewest measured), or nil.
    static func bestSet(_ reps: [Rep]) -> FrameSummary? {
        reps.filter { $0.isAnalyzed && !$0.isSample }.map { summary($0, .set) }.filter(\.canAssess)
            .max { a, b in
                let ra = Double(a.inRange) / Double(a.assessed), rb = Double(b.inRange) / Double(b.assessed)
                return ra == rb ? a.inRange < b.inRange : ra < rb
            }
    }

    /// Consecutive days with at least one start, ending today (or yesterday, so it isn't lost before practice).
    static func dayStreak(_ reps: [Rep], now: Date = Date(), calendar: Calendar = .current) -> Int {
        let days = Set(reps.filter { !$0.isSample }.map { calendar.startOfDay(for: $0.date) })
        var day = calendar.startOfDay(for: now)
        if !days.contains(day) { day = calendar.date(byAdding: .day, value: -1, to: day)! }
        var streak = 0
        while days.contains(day) {
            streak += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        return streak
    }

    static func summary(_ rep: Rep, _ kind: FrameKind) -> FrameSummary {
        FrameSummary(metrics: rep.frames[kind]?.metrics ?? [])
    }
}

// MARK: - Rep row

/// One saved rep in the log: thumbnail, time, the two scores, the note.
struct RepRow: View {
    let rep: Rep
    @ObservedObject private var store = RepStore.shared

    var body: some View {
        HStack(spacing: Theme.Space.lg) {
            thumbnail
                .frame(width: 64, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.sm))
            VStack(alignment: .leading, spacing: 5) {
                Text(rep.date.repLabel)
                    .font(Theme.Fonts.heading)
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                scores
                if !rep.note.isEmpty {
                    Text(rep.note).textStyle(.small).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "arrow.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.textMuted)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Theme.Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rep.date.repLabel). \(rep.summary)\(rep.note.isEmpty ? "" : ". Note: \(rep.note)")")
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var scores: some View {
        if !rep.isAnalyzed {
            Text(rep.source == .imported ? "Imported · not checked yet" : "Not checked yet").textStyle(.small)
        } else {
            // Full words when there's room, a compact form when there isn't; never wraps.
            ViewThatFits(in: .horizontal) {
                scoreLine(short: false)
                scoreLine(short: true)
            }
        }
    }

    private func scoreLine(short: Bool) -> some View {
        HStack(spacing: Theme.Space.md) {
            ForEach(FrameKind.allCases) { kind in
                let summary = RepStats.summary(rep, kind)
                HStack(spacing: 5) {
                    Circle().fill(Theme.color(for: kind)).frame(width: 7, height: 7)
                    Text(short ? (kind == .set ? "Set" : "Clear") : kind.shortTitle)
                        .font(Theme.Fonts.small).foregroundStyle(Theme.textMuted)
                    Text(summary.canAssess ? "\(summary.inRange)/\(summary.assessed)" : "–")
                        .font(Theme.Fonts.smallBold).foregroundStyle(Theme.text).monospacedDigit()
                }
                .fixedSize()
            }
            if rep.source == .imported {
                Text("Imported").font(Theme.Fonts.small).foregroundStyle(Theme.textMuted).fixedSize()
            }
            if rep.isSample { sampleTag }
        }
        .lineLimit(1)
    }

    private var sampleTag: some View {
        Text("Sample")
            .font(Theme.Fonts.roboto(.bold, 11, relativeTo: .caption2))
            .foregroundStyle(Theme.orange)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(Theme.orangeSoft.opacity(0.6)))
            .fixedSize()
    }

    @ViewBuilder private var thumbnail: some View {
        let _ = store.thumbnailVersion
        if let image = UIImage(contentsOfFile: store.thumbnailURL(for: rep).path) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            ZStack {
                Theme.panel
                Image(systemName: "video.fill").font(.system(size: 13)).foregroundStyle(Theme.onDarkMuted)
            }
        }
    }
}

extension Date {
    /// "Today · 4:32 PM", "Yesterday · 9:05 AM", or "Mar 3 · 4:32 PM".
    var repLabel: String {
        let cal = Calendar.current
        let day = cal.isDateInToday(self) ? "Today"
            : cal.isDateInYesterday(self) ? "Yesterday"
            : formatted(.dateTime.month(.abbreviated).day())
        return "\(day) · \(formatted(date: .omitted, time: .shortened))"
    }
}

/// A video picked from Photos, copied into the app's temporary folder.
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("import-\(UUID().uuidString)")
                .appendingPathExtension(ext)
            try FileManager.default.copyItem(at: received.file, to: dest)
            return PickedMovie(url: dest)
        }
    }
}
