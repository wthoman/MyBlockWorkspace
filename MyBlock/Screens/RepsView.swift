// Reps: the log. A navy header, a trend card for the last checked reps, then every rep grouped
// by practice session, newest first. Empty until the first start is recorded.

import SwiftUI

struct RepsView: View {
    let onOpen: (UUID) -> Void
    let onStart: () -> Void
    var onSettings: () -> Void = {}

    @ObservedObject private var store = RepStore.shared
    @State private var pendingDelete: Rep?

    private var sessions: [(id: UUID, date: Date, reps: [Rep])] {
        var order: [UUID] = []
        var groups: [UUID: [Rep]] = [:]
        for rep in store.reps {
            if groups[rep.sessionID] == nil { order.append(rep.sessionID) }
            groups[rep.sessionID, default: []].append(rep)
        }
        return order.map { id in (id, groups[id]!.first!.date, groups[id]!) }
    }

    private var subtitle: String {
        let reps = store.reps.count
        guard reps > 0 else { return "Every start you record, in one place." }
        let sessions = RepStats.sessionCount(store.reps)
        return "\(reps) start\(reps == 1 ? "" : "s") across \(sessions) session\(sessions == 1 ? "" : "s")."
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(eyebrow: "Start log", lead: "Your", accent: "starts.", subtitle: subtitle) {
                IconButton(systemName: "slider.horizontal.3", label: "Settings", style: .disc, action: onSettings)
                    .padding(.trailing, -6)
                    .padding(.vertical, -10)
            }
            if store.reps.isEmpty {
                emptyState
            } else {
                ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                        // Only once there's a real start: a row of zeros helps no one.
                        if store.reps.contains(where: { !$0.isSample }) {
                            ProgressRow(reps: store.reps)
                        }
                        if !StartProgress.checkedStarts(store.reps).isEmpty {
                            ProgressCard(reps: store.reps)
                        }
                        let changes = StartProgress.metricChanges(store.reps)
                        if !changes.isEmpty {
                            ThenNowCard(changes: changes, groupSize: min(StartProgress.window, StartProgress.checkedStarts(store.reps).count / 2))
                                .id("thenNow")
                        }
                        ForEach(sessions, id: \.id) { session in
                            sessionGroup(session)
                        }
                    }
                    .padding(.horizontal, Theme.Space.gutter)
                    .padding(.top, Theme.Space.xl)
                    .padding(.bottom, Theme.Space.xxxl)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                }
                #if DEBUG
                .onAppear {
                    if let target = UserDefaults.standard.string(forKey: "debugScrollStarts") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { proxy.scrollTo(target, anchor: .top) }
                    }
                }
                #endif
                }
            }
        }
        .background(Theme.canvas)
        .lightPage()
        .confirmationDialog("Delete this start?", isPresented: Binding(isPresent: $pendingDelete), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if let rep = pendingDelete { store.delete(rep.id) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The video and its results will be removed from this iPhone.")
        }
    }

    private func sessionGroup(_ session: (id: UUID, date: Date, reps: [Rep])) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading(title: session.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                           trailing: "\(session.reps.count) start\(session.reps.count == 1 ? "" : "s")")
            ForEach(Array(session.reps.enumerated()), id: \.element.id) { index, rep in
                if index > 0 { Rule() }
                Button { onOpen(rep.id) } label: { RepRow(rep: rep) }
                    .buttonStyle(PressFade())
                    .contextMenu {
                        ShareLink(item: store.videoURL(for: rep)) { Label("Share original video", systemImage: "square.and.arrow.up") }
                        Button(role: .destructive) { pendingDelete = rep } label: { Label("Delete", systemImage: "trash") }
                    }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: Theme.Space.md) {
            ZStack {
                Circle().strokeBorder(Theme.navy, lineWidth: 3)
                Circle().fill(Theme.orange).padding(15)
            }
            .frame(width: 68, height: 68)
            .accessibilityHidden(true)
            Text("No starts yet")
                .font(Theme.Fonts.display(30, relativeTo: .title))
                .foregroundStyle(Theme.text)
                .padding(.top, Theme.Space.sm)
            Text("Every start you record lands here.")
                .textStyle(.small)
                .multilineTextAlignment(.center)
            MBButton(label: "Record your first start", variant: .dark, fill: false, action: onStart)
                .padding(.top, Theme.Space.sm)
            Button {
                if let rep = try? SampleStart.add() { onOpen(rep.id) }
            } label: {
                Text("Or see a sample start")
                    .font(Theme.Fonts.textButton)
                    .foregroundStyle(Theme.orange)
                    .frame(minHeight: Theme.minTouch)
            }
            .buttonStyle(PressFade())
        }
        .padding(Theme.Space.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Scores over time, earliest start on the left, with a one-line summary per part of the start.
private struct ProgressCard: View {
    let reps: [Rep]

    var body: some View {
        let setPoints = StartProgress.points(reps, kind: .set)
        let clearPoints = StartProgress.points(reps, kind: .clearance)
        let all = setPoints + clearPoints
        let comparisons = FrameKind.allCases.compactMap { kind -> (FrameKind, Double, Double, Int)? in
            guard let c = StartProgress.firstVsLatest(kind == .set ? setPoints : clearPoints) else { return nil }
            return (kind, c.first, c.latest, c.group)
        }

        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("Your progress").font(Theme.Fonts.heading).foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Text(comparisons.isEmpty
                     ? "Share of checks in the recommended range, start by start. A first-vs-latest comparison appears after 4 checked starts."
                     : "Share of checks in the recommended range: your first \(comparisons[0].3) starts vs your latest \(comparisons[0].3).")
                    .textStyle(.small)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // First vs latest, one row per part of the start: the headline numbers.
            if !comparisons.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(comparisons.enumerated()), id: \.offset) { i, c in
                        if i > 0 { Rule() }
                        comparisonRow(kind: c.0, first: c.1, latest: c.2)
                    }
                }
            }

            if Set(all.map(\.index)).count >= 2 {
                HStack(spacing: Theme.Space.lg) {
                    ForEach(FrameKind.allCases) { kind in
                        HStack(spacing: 6) {
                            Capsule().fill(Theme.color(for: kind)).frame(width: 14, height: 3)
                            Text(kind.title).font(Theme.Fonts.small).foregroundStyle(Theme.text)
                        }
                    }
                }
                VStack(spacing: 2) {
                    ProgressChart(points: all)
                    HStack {
                        Text("First start")
                        Spacer()
                        Text("Latest")
                    }
                    .font(Theme.Fonts.roboto(.medium, 11, relativeTo: .caption2))
                    .foregroundStyle(Theme.textMuted)
                    .padding(.leading, 36)
                }
                Text("Dots are single starts; lines are your 3-start average. Tap the chart to see one start.")
                    .textStyle(.small)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Record and check one more start to see your trend line.")
                    .textStyle(.small)
            }
        }
        .card()
    }
}

private extension ProgressCard {
    func comparisonRow(kind: FrameKind, first: Double, latest: Double) -> some View {
        let change = latest - first
        return HStack(alignment: .center, spacing: Theme.Space.md) {
            KeyDot(color: Theme.color(for: kind), size: 10)
            Text(kind.title).font(Theme.Fonts.label).foregroundStyle(Theme.text)
            Spacer(minLength: Theme.Space.sm)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(Int(first.rounded()))%").font(Theme.Fonts.label).foregroundStyle(Theme.textMuted)
                Image(systemName: "arrow.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.textMuted)
                Text("\(Int(latest.rounded()))%").font(Theme.Fonts.number).foregroundStyle(Theme.text)
            }
            Image(systemName: change >= 5 ? "arrow.up.right.circle.fill" : change <= -5 ? "arrow.down.right.circle.fill" : "equal.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(change >= 5 ? Theme.gradeGood : change <= -5 ? Theme.gradeOff : Theme.textMuted)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Theme.Space.md)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.title): \(Int(first.rounded())) percent of checks in range at first, \(Int(latest.rounded())) percent now.")
    }
}

/// Each measurement's early average next to its recent one, on its recommended range, most improved first.
private struct ThenNowCard: View {
    let changes: [StartProgress.MetricChange]
    let groupSize: Int
    @State private var showAll = false
    private static let shown = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("Then vs now").font(Theme.Fonts.heading).foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                Text("Your first \(groupSize) starts compared with your latest \(groupSize). The shaded band is what coaches aim for.")
                    .textStyle(.small)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Theme.Space.lg) {
                    HStack(spacing: 6) {
                        Circle().strokeBorder(Theme.navy.opacity(0.55), lineWidth: 2).frame(width: 10, height: 10)
                        Text("Then").font(Theme.Fonts.small).foregroundStyle(Theme.text)
                    }
                    HStack(spacing: 6) {
                        KeyDot(color: Theme.navy, size: 10)
                        Text("Now").font(Theme.Fonts.small).foregroundStyle(Theme.text)
                    }
                }
                .padding(.top, 2)
            }
            .padding(.bottom, Theme.Space.sm)

            ForEach(showAll ? changes : Array(changes.prefix(Self.shown))) { change in
                Rule()
                row(change)
            }
            if changes.count > Self.shown {
                Rule()
                Button(showAll ? "Show fewer" : "Show all \(changes.count) measurements") {
                    withAnimation(.easeInOut(duration: 0.2)) { showAll.toggle() }
                }
                .font(Theme.Fonts.textButton)
                .foregroundStyle(Theme.orange)
                .frame(maxWidth: .infinity, minHeight: Theme.minTouch)
            }
        }
        .card()
    }

    private func row(_ c: StartProgress.MetricChange) -> some View {
        let nowGrade: Grade = c.green.contains(c.now) ? .green : (c.yellow.contains(c.now) ? .yellow : .red)
        let verdict = c.nowInRange && !c.green.contains(c.then) ? "Now in range"
            : c.improvement > 2 ? "Closer to range" : c.improvement < -2 ? "Further from range"
            : c.nowInRange ? "Still in range" : "About the same"
        return VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    KeyDot(color: Theme.color(for: c.kind))
                    Text(c.label).font(Theme.Fonts.heading).foregroundStyle(Theme.text)
                }
                Spacer(minLength: Theme.Space.sm)
                Text("\(Int(c.then.rounded()))° → \(Int(c.now.rounded()))°")
                    .font(Theme.Fonts.label).foregroundStyle(Theme.text)
                    .fixedSize()
            }
            RangeBar(value: c.now, green: c.green, yellow: c.yellow, grade: nowGrade, then: c.then)
            HStack(spacing: 6) {
                Image(systemName: c.improvement > 2 || (c.nowInRange && !c.green.contains(c.then)) ? "arrow.up.right"
                      : c.improvement < -2 ? "arrow.down.right" : "equal")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(c.improvement < -2 ? Theme.gradeOff : Theme.gradeGood)
                Text(verdict).font(Theme.Fonts.smallBold).foregroundStyle(Theme.text)
            }
        }
        .padding(.vertical, Theme.Space.lg)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(c.label): \(Int(c.then.rounded())) degrees then, \(Int(c.now.rounded())) now. \(verdict).")
    }
}

/// This week, best set position and day streak, side by side.
private struct ProgressRow: View {
    let reps: [Rep]

    var body: some View {
        let week = RepStats.startsThisWeek(reps)
        let best = RepStats.bestSet(reps)
        let streak = RepStats.dayStreak(reps)
        HStack(alignment: .top, spacing: 0) {
            stat(value: "\(week)", suffix: nil, label: week == 1 ? "start this week" : "starts this week")
            divider
            stat(value: best.map { "\($0.inRange)" } ?? "–", suffix: best.map { "/\($0.assessed)" },
                 label: "best set position")
            divider
            stat(value: "\(streak)", suffix: nil, label: streak == 1 ? "day in a row" : "days in a row")
        }
        .padding(.vertical, Theme.Space.xl)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1, height: 44)
    }

    private func stat(value: String, suffix: String?, label: String) -> some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value).font(Theme.Fonts.number).foregroundStyle(Theme.text)
                if let suffix { Text(suffix).font(Theme.Fonts.display(17, relativeTo: .body, weight: .extraBold)).foregroundStyle(Theme.textMuted) }
            }
            Text(label).font(Theme.Fonts.small).foregroundStyle(Theme.textMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.Space.sm)
        .accessibilityElement(children: .combine)
    }
}
