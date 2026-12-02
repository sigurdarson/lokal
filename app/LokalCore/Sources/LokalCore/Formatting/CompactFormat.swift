import Foundation

/// Short, panel-friendly renderings of durations and sizes.
public enum CompactFormat {
    /// "12 s", "5 min", "3 h 12 min", "2 d 4 h". Negative input is treated as zero.
    public static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        if days > 0 { return hours > 0 ? "\(days) d \(hours) h" : "\(days) d" }
        if hours > 0 { return minutes > 0 ? "\(hours) h \(minutes) min" : "\(hours) h" }
        if minutes > 0 { return "\(minutes) min" }
        return "\(total) s"
    }

    /// "820 KB", "182 MB", "1.4 GB". Binary units, as Activity Monitor shows memory.
    public static func memory(_ bytes: UInt64) -> String {
        let units = ["bytes", "KB", "MB", "GB", "TB"]
        var value = Double(bytes)
        var unit = 0
        while value >= 1024, unit < units.count - 1 {
            value /= 1024
            unit += 1
        }
        if unit == 0 { return "\(bytes) bytes" }
        let digits = value < 10 && unit >= 3 ? 1 : 0
        return String(format: "%.\(digits)f %@", value, units[unit])
    }

    /// "0.4%", "12%", "230%". One decimal below 10.
    public static func percent(_ value: Double) -> String {
        let clamped = max(0, value)
        return clamped < 10 ? String(format: "%.1f%%", clamped) : String(format: "%.0f%%", clamped)
    }

    /// "~/Code/lokal" for paths inside the home folder.
    public static func path(_ path: String, home: String = NSHomeDirectory()) -> String {
        guard !home.isEmpty, path == home || path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }
}
