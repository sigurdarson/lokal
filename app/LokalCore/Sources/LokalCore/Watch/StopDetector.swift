import Foundation

/// Notices when a monitored port stops listening, ignoring blips such as a dev server restarting.
///
/// Feed it the monitored ports that are listening after every scan. A port that was seen and then goes missing
/// is reported once it has stayed missing for the grace period, measured across at least two scans.
public struct StopDetector: Sendable {
    public struct Stopped: Sendable, Hashable {
        public let port: UInt16
        public let label: String

        public init(port: UInt16, label: String) {
            self.port = port
            self.label = label
        }
    }

    public let gracePeriod: TimeInterval
    private var known: [UInt16: String] = [:]
    private var missingSince: [UInt16: Date] = [:]

    public init(gracePeriod: TimeInterval = 4) {
        self.gracePeriod = gracePeriod
    }

    /// Records one scan. `listening` maps each monitored port that is up to its display label.
    /// Returns the ports that have now been down for longer than the grace period.
    public mutating func update(listening: [UInt16: String], at now: Date = Date()) -> [Stopped] {
        var stopped: [Stopped] = []
        for (port, label) in known.sorted(by: { $0.key < $1.key }) where listening[port] == nil {
            guard let since = missingSince[port] else {
                missingSince[port] = now
                continue
            }
            if now.timeIntervalSince(since) >= gracePeriod {
                stopped.append(Stopped(port: port, label: label))
                known[port] = nil
                missingSince[port] = nil
            }
        }
        for (port, label) in listening {
            known[port] = label
            missingSince[port] = nil
        }
        return stopped
    }

    /// Stop tracking a port, for example because Lokal is about to kill it or the user stopped watching it.
    public mutating func forget(_ port: UInt16) {
        known[port] = nil
        missingSince[port] = nil
    }

    public mutating func reset() {
        known.removeAll()
        missingSince.removeAll()
    }
}
