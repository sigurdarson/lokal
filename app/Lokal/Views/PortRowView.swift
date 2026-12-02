import LokalCore
import SwiftUI

/// One listening port. Name and chips on the first line, port and page title (or process) on the second,
/// open and kill controls on the right. Clicking the row shows its details; double-clicking opens it.
struct PortRowView: View {
    @Environment(AppModel.self) private var model
    let entry: PortEntry

    private var killState: KillState? { model.killStates[entry.id] }
    private var expanded: Bool { model.isExpanded(entry) }
    private var probe: HTTPProbeResult? { model.probe(for: entry) }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            row
            if expanded {
                PortDetailView(entry: entry)
                    .transition(detailTransition)
            }
        }
        .background { card }
        .padding(.horizontal, Theme.rowOuterInset)
        // Space only below the card: the row itself never moves when it opens, the card grows downward.
        .padding(.bottom, expanded ? 4 : 0)
    }

    /// The expanded row lifts into a card: hairline border, soft shadow in light mode, darker well in dark.
    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
        return
            shape
            .fill(Theme.surfaceCard)
            .overlay(shape.strokeBorder(Theme.borderDecorative, lineWidth: 1))
            .shadow(color: Theme.shadowCard, radius: 12, y: 4)
            .opacity(expanded ? 1 : 0)
            .scaleEffect(expanded || reduceMotion ? 1 : 0.985, anchor: .top)
    }

    /// Details settle in from just above with a slight scale; they leave with a quick fade so collapsing feels
    /// immediate.
    private var detailTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(y: -6)).combined(with: .scale(scale: 0.98, anchor: .top)),
            removal: .opacity.animation(Theme.fast)
        )
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(spacing: 0) {
                info
                Spacer(minLength: 8)
            }
            .contentShape(Rectangle())
            // Single click opens details at once; a second click opens the browser (and the panel closes).
            // Kept off the trailing controls so double-clicking them never opens anything.
            .onTapGesture { model.toggleDetails(entry) }
            .simultaneousGesture(TapGesture(count: 2).onEnded { model.open(entry) })

            HStack(spacing: Theme.iconButtonSpacing) {
                if killState == nil {
                    IconButton(symbol: "arrow.up.right.square", title: "Open in browser") {
                        model.open(entry)
                    }
                    .disabled(!entry.opensInBrowser)
                    .transition(.opacity)
                }
                KillButton(entry: entry)
            }
            .animation(Theme.springPop, value: killState == nil)
        }
        .padding(.horizontal, Theme.cardPadding)
        .padding(.vertical, 7)
        .hoverWash(cornerRadius: Theme.radiusMedium)
        .contextMenu { menuItems }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(entry.label), port \(String(entry.port)), \(secondaryText)")
        .accessibilityAction(named: expanded ? "Hide details" : "Show details") { model.toggleDetails(entry) }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(entry.label)
                    .font(Theme.bodyMedium)
                    .foregroundStyle(Theme.textAAA)
                    .lineLimit(1)
                if let project = entry.project, project.name != project.groupName {
                    chip(project.name)
                }
                if let probe, probe.isUnhealthy {
                    unhealthyChip(probe)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
                if model.isWatched(entry.port) {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.nontextAA)
                        .help("Watched")
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                }
                if entry.socket.isExposedToNetwork {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.nontextAA)
                        .help("Listening on all interfaces, reachable from the network")
                }
            }
            .animation(Theme.springPop, value: model.isWatched(entry.port))
            HStack(spacing: 0) {
                Text(verbatim: String(entry.port))
                    .font(Theme.captionMono)
                    .foregroundStyle(Theme.textMutedAAA)
                Text(verbatim: " · " + secondaryText)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textAA)
                    .contentTransition(.interpolate)
            }
            .lineLimit(1)
        }
    }

    /// The page title says more than "node · 1234"; the process moves to the details.
    private var secondaryText: String {
        probe?.title ?? entry.detail
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(Theme.chip)
            .foregroundStyle(Theme.textAA)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Theme.surfaceSunken, in: Capsule())
            .lineLimit(1)
    }

    private func unhealthyChip(_ probe: HTTPProbeResult) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 8))
            Text(probe.status.map(String.init) ?? "No response")
        }
        .font(Theme.chip)
        .foregroundStyle(Theme.textOnInverseAAA)
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
        .background(Theme.surfaceInverse, in: Capsule())
        .lineLimit(1)
        .help(probe.summary)
        .accessibilityLabel("Web server problem: \(probe.summary)")
    }

    @ViewBuilder
    private var menuItems: some View {
        Button("Open in browser") { model.open(entry) }
            .disabled(!entry.opensInBrowser)
        Button("Copy URL") { model.copyURL(entry) }
        Button(expanded ? "Hide details" : "Show details") { model.toggleDetails(entry) }
        Button(
            model.isWatched(entry.port)
                ? "Stop watching port \(String(entry.port))" : "Watch port \(String(entry.port))"
        ) {
            model.toggleWatch(entry)
        }
        if model.hasProjectActions(entry) {
            Divider()
            Button("Reveal in Finder") { model.revealInFinder(entry) }
            Button("Open in editor") { model.openInEditor(entry) }
            Button("Open in terminal") { model.openInTerminal(entry) }
        }
        Divider()
        Button("Kill process…") { model.requestKill(entry) }
        Button("Kill immediately") { model.requestKill(entry, skipConfirmation: true) }
    }
}
