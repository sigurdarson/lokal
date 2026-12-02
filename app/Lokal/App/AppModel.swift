import AppKit
import Foundation
import LokalCore
import Observation
import SwiftUI

/// Per-row kill progress. Absent means idle.
enum KillState: Equatable {
    case confirming
    case killing
    case failed(String)
}

/// Countdown for an inline kill confirmation. `deadline` is nil while the pointer hovers the control.
struct KillConfirmation: Equatable {
    static let duration: TimeInterval = 4

    var deadline: Date?
    var remaining: TimeInterval

    func fractionRemaining(at now: Date) -> Double {
        let seconds = deadline.map { max(0, $0.timeIntervalSince(now)) } ?? remaining
        return min(1, max(0, seconds / Self.duration))
    }
}

/// The latest HTTP probe of one entry, tied to the process that answered it.
struct ProbeRecord: Equatable {
    let result: HTTPProbeResult
    let probedAt: Date
    let identity: ProcessIdentity
}

/// Live resource figures for the expanded row.
struct ResourceUsage: Equatable {
    let entryID: String
    let memoryBytes: UInt64
    let cpuPercent: Double?
    let threadCount: Int?
}

/// Owns the current snapshot, the polling lifecycle, kill confirmations and all row actions.
@Observable
final class AppModel {
    private(set) var snapshot: Snapshot = .empty
    private(set) var hasScannedOnce = false
    private(set) var isRefreshing = false
    private(set) var isPanelVisible = false
    private(set) var killStates: [String: KillState] = [:]
    private(set) var confirmations: [String: KillConfirmation] = [:]
    /// The row showing its details. One at a time.
    private(set) var expandedEntryID: String?
    private(set) var probes: [String: ProbeRecord] = [:]
    private(set) var usage: ResourceUsage?
    /// Where a phone on the same network can reach the expanded row, when it can.
    private(set) var phoneURL: URL?
    private(set) var notificationsDenied = false

    let preferences = Preferences()

    @ObservationIgnored private let scanner = PortScanner()
    @ObservationIgnored private let terminator = ProcessTerminator()
    @ObservationIgnored private var pollingTask: Task<Void, Never>?
    @ObservationIgnored private var backgroundTask: Task<Void, Never>?
    @ObservationIgnored private var confirmationTimers: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var failureTimers: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private let httpProbe = HTTPProbe()
    @ObservationIgnored private var probesInFlight: Set<String> = []
    @ObservationIgnored private var reprobeOnNextRefresh = false
    @ObservationIgnored private var lastSample: ProcessSample?
    @ObservationIgnored private var stopDetector = StopDetector()
    @ObservationIgnored private let notifier = Notifier()

    static let panelPollingInterval: Duration = .seconds(2)
    static let badgePollingInterval: Duration = .seconds(30)
    static let alertPollingInterval: Duration = .seconds(5)
    /// Opening the panel re-checks web servers whose last answer is older than this.
    static let probeMaximumAge: TimeInterval = 10

    init() {
        updateBackgroundPolling()
        Task { await refreshNotificationAuthorization() }
    }

    /// What the header and badge count: everything, or only primary ports when auxiliary ones are folded.
    var listeningCount: Int {
        preferences.showsAuxiliaryPorts ? snapshot.entries.count : snapshot.primaryCount
    }

    /// Groups with something to show. A group whose ports are all folded away would only be an empty header.
    var visibleGroups: [ProjectGroup] {
        preferences.showsAuxiliaryPorts ? snapshot.groups : snapshot.groups.filter { !$0.primaryEntries.isEmpty }
    }

    var hiddenCount: Int {
        preferences.showsAuxiliaryPorts ? 0 : snapshot.auxiliaryCount
    }

    // MARK: - Group folding

    func isCollapsed(_ groupID: String) -> Bool {
        preferences.collapsedGroups.contains(groupID)
    }

    func toggleCollapsed(_ groupID: String) {
        if preferences.collapsedGroups.contains(groupID) {
            preferences.collapsedGroups.remove(groupID)
        } else {
            preferences.collapsedGroups.insert(groupID)
        }
    }

    // MARK: - Lifecycle

    func panelDidAppear() {
        isPanelVisible = true
        reprobeOnNextRefresh = true
        backgroundTask?.cancel()
        backgroundTask = nil
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: Self.panelPollingInterval)
            }
        }
    }

    func panelDidDisappear() {
        isPanelVisible = false
        pollingTask?.cancel()
        pollingTask = nil
        for id in Array(confirmations.keys) { cancelConfirmation(id) }
        updateBackgroundPolling()
    }

    /// Background polling runs only for what the user asked for: stop alerts (every 5 s) or the badge count
    /// (every 30 s). Otherwise Lokal scans only while the panel is open.
    func updateBackgroundPolling() {
        backgroundTask?.cancel()
        backgroundTask = nil
        guard !isPanelVisible else { return }
        let interval: Duration
        if alertsNeedPolling {
            interval = Self.alertPollingInterval
        } else if preferences.showsBadge {
            interval = Self.badgePollingInterval
        } else {
            return
        }
        backgroundTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: interval, tolerance: .seconds(1))
            }
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let next = await scanner.snapshot()
        snapshot = next
        hasScannedOnce = true
        let ids = Set(next.entries.map(\.id))
        for id in killStates.keys where !ids.contains(id) {
            clearKillState(id)
        }
        probes = probes.filter { ids.contains($0.key) }
        if let expandedEntryID, !ids.contains(expandedEntryID) {
            collapseDetails()
        }
        detectStops()
        guard isPanelVisible else { return }
        probeWebServers(maximumAge: reprobeOnNextRefresh ? Self.probeMaximumAge : .infinity)
        reprobeOnNextRefresh = false
        updateExpandedDetails()
    }

    // MARK: - Kill

    func requestKill(_ entry: PortEntry, skipConfirmation: Bool = false) {
        if skipConfirmation {
            Task { await kill(entry) }
        } else {
            beginConfirmation(entry.id)
        }
    }

    func beginConfirmation(_ id: String) {
        for other in Array(confirmations.keys) where other != id { cancelConfirmation(other) }
        setKillState(id, .confirming)
        confirmations[id] = KillConfirmation(
            deadline: Date().addingTimeInterval(KillConfirmation.duration), remaining: KillConfirmation.duration)
        scheduleRevert(id, after: KillConfirmation.duration)
    }

    /// Hovering the control pauses the countdown; leaving resumes it from where it was.
    func setConfirmationPaused(_ id: String, _ paused: Bool) {
        guard var confirmation = confirmations[id], killStates[id] == .confirming else { return }
        if paused, let deadline = confirmation.deadline {
            confirmation.remaining = max(0.5, deadline.timeIntervalSinceNow)
            confirmation.deadline = nil
            confirmationTimers[id]?.cancel()
        } else if !paused, confirmation.deadline == nil {
            confirmation.deadline = Date().addingTimeInterval(confirmation.remaining)
            scheduleRevert(id, after: confirmation.remaining)
        }
        confirmations[id] = confirmation
    }

    func cancelConfirmation(_ id: String) {
        guard killStates[id] == .confirming else { return }
        clearKillState(id)
    }

    func confirmKill(_ entry: PortEntry) {
        guard killStates[entry.id] == .confirming else { return }
        Task { await kill(entry) }
    }

    private func kill(_ entry: PortEntry) async {
        confirmationTimers[entry.id]?.cancel()
        confirmations[entry.id] = nil
        setKillState(entry.id, .killing)

        do {
            try terminator.terminate(entry.pid)
            // Stopping it on purpose is not something to be alerted about.
            stopDetector.forget(entry.port)
        } catch {
            fail(entry.id, message(for: error))
            return
        }

        try? await Task.sleep(for: .milliseconds(800))
        await refresh()

        if isStillListening(entry), preferences.forceKill {
            try? await Task.sleep(for: .milliseconds(1200))
            if isStillListening(entry) {
                try? terminator.forceKill(entry.pid)
                try? await Task.sleep(for: .milliseconds(400))
                await refresh()
            }
        }

        if isStillListening(entry) {
            fail(entry.id, "Still running")
        } else {
            clearKillState(entry.id)
        }
    }

    private func isStillListening(_ entry: PortEntry) -> Bool {
        snapshot.entries.contains { $0.id == entry.id && $0.process.identity == entry.process.identity }
    }

    private func fail(_ id: String, _ message: String) {
        setKillState(id, .failed(message))
        failureTimers[id]?.cancel()
        failureTimers[id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            if case .failed = self?.killStates[id] { self?.clearKillState(id) }
        }
    }

    private func scheduleRevert(_ id: String, after seconds: TimeInterval) {
        confirmationTimers[id]?.cancel()
        confirmationTimers[id] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.cancelConfirmation(id)
        }
    }

    private func clearKillState(_ id: String) {
        confirmationTimers[id]?.cancel()
        confirmationTimers[id] = nil
        failureTimers[id]?.cancel()
        failureTimers[id] = nil
        confirmations[id] = nil
        setKillState(id, nil)
    }

    /// Mutations of kill state are wrapped in an animation so views morph rather than snap.
    private func setKillState(_ id: String, _ state: KillState?) {
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(duration: 0.26, bounce: 0.35)) {
            killStates[id] = state
        }
    }

    private func message(for error: any Error) -> String {
        switch error as? ProcessTerminator.Failure {
        case .notPermitted: "Not permitted"
        case .noSuchProcess: "Already gone"
        default: "Failed"
        }
    }

    // MARK: - Row actions

    func open(_ entry: PortEntry) {
        NSWorkspace.shared.open(entry.url)
    }

    func copyURL(_ entry: PortEntry) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(entry.url.absoluteString, forType: .string)
    }

    func revealInFinder(_ entry: PortEntry) {
        guard let path = entry.project?.path ?? entry.process.workingDirectory else { return }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path)
    }

    func openInEditor(_ entry: PortEntry) {
        guard let path = editorPath(for: entry) else { return }
        AppLauncher.open(path, preferredBundleID: preferences.editorBundleID, fallbacks: AppLauncher.knownEditors)
    }

    func openInTerminal(_ entry: PortEntry) {
        guard let path = entry.project?.path ?? entry.process.workingDirectory else { return }
        AppLauncher.open(path, preferredBundleID: preferences.terminalBundleID, fallbacks: AppLauncher.knownTerminals)
    }

    /// Editors want the repository root; a monorepo package on its own loses context.
    private func editorPath(for entry: PortEntry) -> String? {
        entry.project?.repositoryPath ?? entry.project?.path ?? entry.process.workingDirectory
    }

    func hasProjectActions(_ entry: PortEntry) -> Bool {
        entry.project != nil || entry.process.workingDirectory.map { $0 != "/" } == true
    }

    func copy(_ url: URL) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(url.absoluteString, forType: .string)
    }

    // MARK: - Details

    func isExpanded(_ entry: PortEntry) -> Bool {
        expandedEntryID == entry.id
    }

    func toggleDetails(_ entry: PortEntry) {
        if isExpanded(entry) {
            collapseDetails()
            return
        }
        withAnimation(detailAnimation) { expandedEntryID = entry.id }
        lastSample = nil
        usage = nil
        updateExpandedDetails()
        probe(entry, maximumAge: 3)
        // A second sample shortly after the first gives a CPU figure without waiting for the next refresh.
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard self?.expandedEntryID == entry.id else { return }
            self?.updateExpandedDetails()
        }
    }

    func collapseDetails() {
        guard expandedEntryID != nil else { return }
        withAnimation(detailAnimation) { expandedEntryID = nil }
        lastSample = nil
        usage = nil
        phoneURL = nil
    }

    private var detailAnimation: Animation {
        Theme.reveal(reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }

    private func updateExpandedDetails() {
        guard let id = expandedEntryID, let entry = snapshot.entries.first(where: { $0.id == id }) else { return }
        phoneURL = LANAddress.phoneURL(for: entry)
        // A container's port is owned by Docker's backend; its CPU and memory say nothing about the container.
        guard entry.container == nil, let sample = ProcessSampler.sample(entry.pid) else {
            usage = nil
            return
        }
        let cpu = lastSample.flatMap { sample.cpuPercent(since: $0) } ?? usage?.cpuPercent
        usage = ResourceUsage(
            entryID: id, memoryBytes: sample.memoryBytes, cpuPercent: cpu, threadCount: sample.threadCount)
        lastSample = sample
    }

    // MARK: - HTTP probes

    func probe(for entry: PortEntry) -> HTTPProbeResult? {
        guard preferences.probesWebServers, let record = probes[entry.id],
            record.identity == entry.process.identity
        else { return nil }
        return record.result
    }

    static func isProbeable(_ entry: PortEntry) -> Bool {
        !HTTPProbe.probeURLs(for: entry).isEmpty
    }

    /// Checks primary web servers that have no recent answer. New servers are checked once when they appear;
    /// opening the panel re-checks anything older than `probeMaximumAge`. No periodic requests beyond that,
    /// so servers that log every request are not flooded.
    private func probeWebServers(maximumAge: TimeInterval) {
        guard preferences.probesWebServers else { return }
        for entry in snapshot.entries where entry.role == .primary {
            probe(entry, maximumAge: maximumAge)
        }
    }

    private func probe(_ entry: PortEntry, maximumAge: TimeInterval) {
        guard preferences.probesWebServers, Self.isProbeable(entry), !probesInFlight.contains(entry.id) else { return }
        if let record = probes[entry.id], record.identity == entry.process.identity,
            Date().timeIntervalSince(record.probedAt) < maximumAge
        {
            return
        }
        probesInFlight.insert(entry.id)
        let probe = httpProbe
        Task { [weak self] in
            let result = await probe.probe(entry)
            guard let self else { return }
            probesInFlight.remove(entry.id)
            guard let result, snapshot.entries.contains(where: { $0.id == entry.id }) else { return }
            withAnimation(Theme.fast) {
                self.probes[entry.id] = ProbeRecord(result: result, probedAt: Date(), identity: entry.process.identity)
            }
        }
    }

    // MARK: - Watching and stop alerts

    func isWatched(_ port: UInt16) -> Bool {
        preferences.watchedPorts.contains { $0.port == port }
    }

    func toggleWatch(_ entry: PortEntry) {
        if isWatched(entry.port) {
            unwatch(entry.port)
        } else {
            preferences.watchedPorts.append(WatchedPort(port: entry.port, label: entry.label))
            preferences.watchedPorts.sort { $0.port < $1.port }
            Task { await ensureNotificationPermission() }
            updateBackgroundPolling()
        }
    }

    func unwatch(_ port: UInt16) {
        withAnimation(Theme.fast) {
            preferences.watchedPorts.removeAll { $0.port == port }
        }
        if preferences.stopAlerts != .projects { stopDetector.forget(port) }
        updateBackgroundPolling()
    }

    /// Watched ports with nothing listening on them right now.
    var watchedNotRunning: [WatchedPort] {
        guard hasScannedOnce else { return [] }
        let listening = Set(snapshot.entries.map(\.port))
        return preferences.watchedPorts.filter { !listening.contains($0.port) }
    }

    func stopAlertsDidChange() {
        stopDetector.reset()
        updateBackgroundPolling()
        Task { await ensureNotificationPermission() }
    }

    private var alertsNeedPolling: Bool {
        switch preferences.stopAlerts {
        case .off: false
        case .watched: !preferences.watchedPorts.isEmpty
        case .projects: true
        }
    }

    private func detectStops() {
        guard preferences.stopAlerts != .off else { return }
        let watched = Dictionary(preferences.watchedPorts.map { ($0.port, $0.label) }) { first, _ in first }
        var listening: [UInt16: String] = [:]
        for entry in snapshot.entries {
            if let label = watched[entry.port] {
                listening[entry.port] = label
            } else if preferences.stopAlerts == .projects, entry.role == .primary, let project = entry.project {
                listening[entry.port] = entry.label == project.name ? entry.label : "\(entry.label) in \(project.name)"
            }
        }
        for stopped in stopDetector.update(listening: listening) {
            notifier.postStopped(label: stopped.label, port: stopped.port)
        }
    }

    private func ensureNotificationPermission() async {
        guard alertsNeedPolling else { return }
        notificationsDenied = await notifier.requestAuthorization() == .denied
    }

    func refreshNotificationAuthorization() async {
        notificationsDenied = await notifier.refreshAuthorization() == .denied
    }
}
