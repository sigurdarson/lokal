import LokalCore
import SwiftUI

/// The expanded part of a row, inside its card: a stats strip (uptime, CPU, memory), a short list of facts,
/// the command line in a well, and a toolbar with watch, phone and the project actions.
struct PortDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: PortEntry

    @State private var showsPhone: Bool
    @State private var copied: CopyTarget?
    /// Bumped on every copy, so an older reset never clears a newer confirmation.
    @State private var copyGeneration = 0
    @State private var hoveringCommand = false

    private enum CopyTarget {
        case url
        case command
        case phoneURL
    }

    init(entry: PortEntry, showsPhone: Bool = false) {
        self.entry = entry
        _showsPhone = State(initialValue: showsPhone)
    }

    private var probe: HTTPProbeResult? { model.probe(for: entry) }
    private var usage: ResourceUsage? { model.usage?.entryID == entry.id ? model.usage : nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if entry.container == nil {
                stats
            }
            facts
            // The wells and the toolbar share one tighter rhythm, so the toolbar reads as part of the group above.
            VStack(alignment: .leading, spacing: Theme.rowInset) {
                if entry.container == nil, !entry.process.arguments.isEmpty {
                    command
                }
                toolbar
                if showsPhone {
                    phone
                        .transition(phoneTransition)
                }
            }
        }
        .padding(.horizontal, Theme.cardPadding)
        .padding(.top, 4)
        .padding(.bottom, Theme.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Stats

    private var stats: some View {
        HStack(alignment: .top, spacing: 0) {
            stat("Running", value: uptime, help: startedHelp)
            statDivider
            stat("CPU", value: usage?.cpuPercent.map(CompactFormat.percent) ?? "–")
            statDivider
            stat("Memory", value: usage.map { CompactFormat.memory($0.memoryBytes) } ?? "–")
        }
        .accessibilityElement(children: .combine)
    }

    private func stat(_ label: String, value: String, help: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: value)
                .font(Theme.statValue)
                .foregroundStyle(Theme.textAAA)
                .contentTransition(.numericText())
                .animation(Theme.fast, value: value)
            Text(label)
                .font(Theme.statLabel)
                .foregroundStyle(Theme.textAA)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(help ?? "")
    }

    private var statDivider: some View {
        Rectangle()
            .fill(Theme.borderDecorative)
            .frame(width: 1, height: 26)
            .padding(.trailing, 12)
    }

    private var started: Date? {
        entry.process.startTime > 0 ? Date(timeIntervalSince1970: TimeInterval(entry.process.startTime)) : nil
    }

    private var uptime: String {
        guard let started else { return "–" }
        return CompactFormat.duration(model.snapshot.capturedAt.timeIntervalSince(started))
    }

    private var startedHelp: String? {
        started.map { "Started \($0.formatted(date: .abbreviated, time: .shortened))" }
    }

    // MARK: Facts

    private var facts: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let probe {
                fact("Status") {
                    HStack(spacing: 6) {
                        statusMark(probe)
                        Text(verbatim: statusText(probe))
                    }
                }
                if let title = probe.title {
                    fact("Title", title, lines: 2)
                }
            } else if model.preferences.probesWebServers, AppModel.isProbeable(entry) {
                fact("Status") {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text("Checking")
                    }
                }
            }
            fact("Address", address)
            if let container = entry.container {
                fact("Container", container.name)
                fact("Image", container.image)
                fact("ID", String(container.id.prefix(12)), monospaced: true)
            } else {
                fact("Process", processText)
                if let directory = entry.process.workingDirectory, directory != "/" {
                    fact("Folder", CompactFormat.path(directory), lines: 2)
                }
            }
        }
    }

    private func fact(_ name: String, _ value: String, monospaced: Bool = false, lines: Int = 1) -> some View {
        fact(name) {
            Text(verbatim: value)
                .font(monospaced ? Theme.captionMono : Theme.caption)
                .lineLimit(lines)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }

    private func fact(_ name: String, @ViewBuilder value: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(name)
                .font(Theme.caption)
                .foregroundStyle(Theme.textAA)
                .frame(width: 58, alignment: .leading)
            value()
                .font(Theme.caption)
                .foregroundStyle(Theme.textMutedAAA)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func statusMark(_ probe: HTTPProbeResult) -> some View {
        if probe.isUnhealthy {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 9))
                .foregroundStyle(Theme.textAAA)
        } else {
            Circle()
                .fill(Theme.textMutedAAA)
                .frame(width: 6, height: 6)
        }
    }

    private func statusText(_ probe: HTTPProbeResult) -> String {
        probe.latency == .zero ? probe.summary : "\(probe.summary) · \(probe.latencyMilliseconds) ms"
    }

    private var processText: String {
        var text = "\(entry.process.name) · \(entry.process.pid)"
        if let threads = usage?.threadCount { text += threads == 1 ? " · 1 thread" : " · \(threads) threads" }
        return text
    }

    private var address: String {
        switch entry.socket.address {
        case .loopback: "This Mac only"
        case .any: "All interfaces"
        case .specific(let address): address
        }
    }

    // MARK: Command

    private var command: some View {
        Text(verbatim: entry.process.commandLine)
            .font(Theme.codeMono)
            .foregroundStyle(Theme.textMutedAAA)
            .lineLimit(3)
            .truncationMode(.middle)
            .textSelection(.enabled)
            .lineSpacing(2)
            .padding(.leading, Theme.rowInset)
            // Room on the right for the copy button that appears on hover.
            .padding(.trailing, 30)
            .padding(.vertical, Theme.rowInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surfaceWell, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
            .overlay(alignment: .topTrailing) {
                IconButton(symbol: "doc.on.doc", title: "Copy command", confirmed: copied == .command) {
                    copy(entry.process.commandLine, as: .command)
                }
                .padding(3)
                .opacity(hoveringCommand || copied == .command ? 1 : 0)
            }
            .onHover { hoveringCommand = $0 }
            .animation(Theme.fast, value: hoveringCommand)
            .accessibilityLabel("Command: \(entry.process.commandLine)")
    }

    // MARK: Toolbar

    private var toolbar: some View {
        HStack(spacing: 6) {
            let watched = model.isWatched(entry.port)
            PillButton(
                symbol: watched ? "pin.fill" : "pin",
                title: watched ? "Watching" : "Watch",
                isOn: watched,
                help: watched
                    ? "Stop watching port \(entry.port)"
                    : "Keep port \(entry.port) in the panel and notify when it stops"
            ) {
                model.toggleWatch(entry)
            }
            if entry.opensInBrowser {
                PillButton(symbol: "qrcode", title: "Phone", isOn: showsPhone, help: "Open on your phone") {
                    withAnimation(Theme.reveal(reduceMotion: reduceMotion)) { showsPhone.toggle() }
                }
            }
            Spacer(minLength: 4)
            HStack(spacing: Theme.iconButtonSpacing) {
                IconButton(symbol: "link", title: "Copy URL", confirmed: copied == .url) {
                    copy(entry.url.absoluteString, as: .url)
                }
                if model.hasProjectActions(entry) {
                    IconButton(symbol: "folder", title: "Reveal in Finder") { model.revealInFinder(entry) }
                    IconButton(symbol: "chevron.left.forwardslash.chevron.right", title: "Open in editor") {
                        model.openInEditor(entry)
                    }
                    IconButton(symbol: "terminal", title: "Open in terminal") { model.openInTerminal(entry) }
                }
            }
        }
    }

    // MARK: Phone

    private var phoneTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.96, anchor: .top)),
            removal: .opacity.animation(Theme.fast)
        )
    }

    private var phone: some View {
        Group {
            if let url = model.phoneURL {
                HStack(alignment: .center, spacing: 14) {
                    qrTile(url)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Open on your phone")
                            .font(Theme.label)
                            .foregroundStyle(Theme.textAAA)
                        Text("Scan with a device on the same network.")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textAA)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: url.absoluteString)
                            .font(Theme.captionMono)
                            .foregroundStyle(Theme.textMutedAAA)
                            .textSelection(.enabled)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .padding(.top, 2)
                        PillButton(
                            symbol: "doc.on.doc",
                            title: copied == .phoneURL ? "Copied" : "Copy address",
                            confirmed: copied == .phoneURL
                        ) {
                            copy(url.absoluteString, as: .phoneURL)
                        }
                        .padding(.top, 4)
                    }
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "iphone.slash")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.nontextAA)
                    Text(phoneUnavailableReason)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textAA)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(Theme.rowInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surfaceWell, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
    }

    /// The code sits on its own light tile with a little breathing room, in both appearances, so it scans.
    @ViewBuilder
    private func qrTile(_ url: URL) -> some View {
        if let image = QRCode.image(for: url.absoluteString) {
            Image(nsImage: image)
                .interpolation(.none)
                .resizable()
                .frame(width: 92, height: 92)
                .padding(4)
                .background(
                    Color(nsColor: Theme.gray50),
                    in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                )
                .accessibilityLabel("QR code for \(url.absoluteString)")
        }
    }

    private var phoneUnavailableReason: String {
        switch entry.socket.address {
        case .loopback:
            "Only reachable from this Mac. Start the server on all interfaces, for example with --host, to open it on your phone."
        case .any, .specific:
            "No network address found. Connect to Wi-Fi or Ethernet to open this on your phone."
        }
    }

    // MARK: Copy feedback

    private func copy(_ string: String, as target: CopyTarget) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
        copied = target
        copyGeneration += 1
        let generation = copyGeneration
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            guard copyGeneration == generation else { return }
            copied = nil
        }
    }
}
