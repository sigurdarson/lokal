import Foundation
import Observation

/// User settings, backed by `UserDefaults`. Observable so views update immediately.
@Observable
final class Preferences {
    private enum Key {
        static let showsBadge = "showsBadge"
        static let forceKill = "forceKill"
        static let editorBundleID = "editorBundleID"
        static let terminalBundleID = "terminalBundleID"
        static let showsAuxiliaryPorts = "showsAuxiliaryPorts"
        static let collapsedGroups = "collapsedGroups"
        static let probesWebServers = "probesWebServers"
        static let stopAlerts = "stopAlerts"
        static let watchedPorts = "watchedPorts"
    }

    /// Which stopped servers deserve a notification.
    enum StopAlerts: String, CaseIterable, Identifiable {
        case off
        case watched
        case projects

        var id: String { rawValue }

        var title: String {
            switch self {
            case .off: "Never"
            case .watched: "Watched ports"
            case .projects: "Watched and project ports"
            }
        }
    }

    private let defaults: UserDefaults

    /// Show the number of listening ports next to the menu bar icon. Enables background polling.
    var showsBadge: Bool {
        didSet { defaults.set(showsBadge, forKey: Key.showsBadge) }
    }

    /// Escalate to SIGKILL when a process ignores SIGTERM.
    var forceKill: Bool {
        didSet { defaults.set(forceKill, forKey: Key.forceKill) }
    }

    /// Empty string means "first installed editor from the known list, else the system default".
    var editorBundleID: String {
        didSet { defaults.set(editorBundleID, forKey: Key.editorBundleID) }
    }

    var terminalBundleID: String {
        didSet { defaults.set(terminalBundleID, forKey: Key.terminalBundleID) }
    }

    /// Group ids the user folded. Remembered across launches.
    var collapsedGroups: Set<String> {
        didSet { defaults.set(Array(collapsedGroups).sorted(), forKey: Key.collapsedGroups) }
    }

    /// Always list auxiliary ports (inspectors, ephemeral sockets, apps, system daemons) instead of folding them per group.
    var showsAuxiliaryPorts: Bool {
        didSet { defaults.set(showsAuxiliaryPorts, forKey: Key.showsAuxiliaryPorts) }
    }

    /// Send one GET to each local web server for its status and page title.
    var probesWebServers: Bool {
        didSet { defaults.set(probesWebServers, forKey: Key.probesWebServers) }
    }

    var stopAlerts: StopAlerts {
        didSet { defaults.set(stopAlerts.rawValue, forKey: Key.stopAlerts) }
    }

    /// Ports the user pinned. Shown even when nothing is listening on them.
    var watchedPorts: [WatchedPort] {
        didSet { defaults.set(try? JSONEncoder().encode(watchedPorts), forKey: Key.watchedPorts) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showsBadge = defaults.bool(forKey: Key.showsBadge)
        forceKill = defaults.object(forKey: Key.forceKill) as? Bool ?? true
        editorBundleID = defaults.string(forKey: Key.editorBundleID) ?? ""
        terminalBundleID = defaults.string(forKey: Key.terminalBundleID) ?? ""
        showsAuxiliaryPorts = defaults.bool(forKey: Key.showsAuxiliaryPorts)
        collapsedGroups = Set(defaults.stringArray(forKey: Key.collapsedGroups) ?? [])
        probesWebServers = defaults.object(forKey: Key.probesWebServers) as? Bool ?? true
        stopAlerts = defaults.string(forKey: Key.stopAlerts).flatMap(StopAlerts.init) ?? .watched
        watchedPorts =
            defaults.data(forKey: Key.watchedPorts).flatMap { try? JSONDecoder().decode([WatchedPort].self, from: $0) }
            ?? []
    }
}

/// A port the user wants to keep an eye on, with the name it had when they pinned it.
struct WatchedPort: Codable, Hashable, Identifiable {
    var port: UInt16
    var label: String

    var id: UInt16 { port }
}
