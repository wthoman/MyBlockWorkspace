// Reps: the log. A navy header, a trend card for the last checked reps, then every rep grouped
// by practice session, newest first. Empty until the first start is recorded.

import SwiftUI

struct RepsView: View {
    let onOpen: (UUID) -> Void
    let onStart: () -> Void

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
        return "\(reps) rep\(reps == 1 ? "" : "s") across \(sessions) session\(sessions == 1 ? "" : "s")."
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderBand(eyebrow: "Rep log", lead: "Your", accent: "reps.", subtitle: subtitle)
            if store.reps.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Space.xl) {
                        TrendCard(reps: RepStats.recentChecked(store.reps))
                        ForEach(sessions, id: \.id) { session in
                            sessionGroup(session)
                        }
                    }
                    .padding(.horizontal, Theme.Space.gutter)
                    .padding(.top, Theme.Space.lg)
                    .padding(.bottom, Theme.Space.xxl)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .background(Theme.canvas)
        .lightPage()
        .confirmationDialog("Delete this rep?", isPresented: Binding(isPresent: $pendingDelete), titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if let rep = pendingDelete { store.delete(rep.id) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The video and its results will be removed from this iPhone.")
        }
    }

    private func sessionGroup(_ session: (id: UUID, date: Date, reps: [Rep])) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading(title: session.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                           trailing: "\(session.reps.count) rep\(session.reps.count == 1 ? "" : "s")")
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
            Text("NO REPS YET")
                .font(Theme.Fonts.display(30, relativeTo: .title))
                .foregroundStyle(Theme.text)
                .padding(.top, Theme.Space.sm)
            Text("Your reps land here after your first start.")
                .textStyle(.small)
                .multilineTextAlignment(.center)
            MBButton(label: "Record your first rep", variant: .dark, fill: false, action: onStart)
                .padding(.top, Theme.Space.sm)
        }
        .padding(Theme.Space.gutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// "Last 8 checked reps": a small bar chart per graded frame, latest bar in full color.
private struct TrendCard: View {
    let reps: [Rep]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Eyebrow(text: reps.count == 1 ? "Last checked rep" : "Last \(reps.count) checked reps")
            if reps.isEmpty {
                Text("Open a rep to check it. Your set position and clearance scores will build up here.")
                    .textStyle(.small)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // Side by side, or stacked at the largest text sizes.
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.lg))
                                                          : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Space.xl))
                layout {
                    ForEach(FrameKind.allCases) { kind in
                        MiniBars(kind: kind, reps: reps)
                    }
                }
            }
        }
        .card()
    }
}

private struct MiniBars: View {
    let kind: FrameKind
    let reps: [Rep]
    private let chartHeight: CGFloat = 46

    var body: some View {
        let summaries = reps.map { RepStats.summary($0, kind) }
        let color = Theme.color(for: kind)
        let soft = kind == .set ? Theme.orangeSoft : Theme.blueSoft
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Eyebrow(text: kind.shortTitle, color: Theme.text, dot: color)
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(summaries.enumerated()), id: \.offset) { index, summary in
                    let ratio = summary.canAssess && summary.assessed > 0
                        ? CGFloat(summary.inRange) / CGFloat(summary.assessed) : 0
                    RoundedRectangle(cornerRadius: 2)
                        .fill(summary.canAssess ? (index == summaries.count - 1 ? color : soft) : Theme.hairline)
                        .frame(height: max(4, chartHeight * ratio))
                        .frame(maxWidth: 16)
                }
            }
            .frame(height: chartHeight, alignment: .bottom)
            Text(latestText(summaries.last)).textStyle(.small).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.title), last \(reps.count) checked reps")
        .accessibilityValue(summaries.map { $0.canAssess ? "\($0.inRange) of \($0.assessed)" : "not assessed" }.joined(separator: ", "))
    }

    private func latestText(_ summary: FrameSummary?) -> String {
        guard let summary, summary.canAssess else { return "Latest: couldn't measure" }
        return "Latest: \(summary.inRange) of \(summary.assessed) look good"
    }
}
