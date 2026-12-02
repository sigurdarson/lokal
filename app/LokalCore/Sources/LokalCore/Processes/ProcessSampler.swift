import Darwin
import Foundation

/// A point-in-time reading of a process's resource counters.
public struct ProcessSample: Sendable, Hashable {
    public let pid: pid_t
    /// Physical memory footprint in bytes, the figure Activity Monitor shows as "Memory".
    public let memoryBytes: UInt64
    /// Total user plus system CPU time consumed so far, in nanoseconds.
    public let cpuTimeNanoseconds: UInt64
    public let threadCount: Int?
    /// Monotonic time the sample was taken, in nanoseconds.
    public let takenAtNanoseconds: UInt64

    public init(
        pid: pid_t, memoryBytes: UInt64, cpuTimeNanoseconds: UInt64, threadCount: Int?, takenAtNanoseconds: UInt64
    ) {
        self.pid = pid
        self.memoryBytes = memoryBytes
        self.cpuTimeNanoseconds = cpuTimeNanoseconds
        self.threadCount = threadCount
        self.takenAtNanoseconds = takenAtNanoseconds
    }

    /// CPU usage between an earlier sample of the same process and this one, as a percentage of one core.
    /// Nil when the samples are from different processes or not in order.
    public func cpuPercent(since earlier: ProcessSample) -> Double? {
        guard earlier.pid == pid, takenAtNanoseconds > earlier.takenAtNanoseconds,
            cpuTimeNanoseconds >= earlier.cpuTimeNanoseconds
        else { return nil }
        let cpu = Double(cpuTimeNanoseconds - earlier.cpuTimeNanoseconds)
        let wall = Double(takenAtNanoseconds - earlier.takenAtNanoseconds)
        return cpu / wall * 100
    }
}

/// Reads memory and CPU counters for a process. Works for processes owned by the current user.
public enum ProcessSampler {
    public static func sample(_ pid: pid_t) -> ProcessSample? {
        guard let usage = Libproc.resourceUsage(of: pid) else { return nil }
        let ticks = usage.ri_user_time &+ usage.ri_system_time
        return ProcessSample(
            pid: pid,
            memoryBytes: usage.ri_phys_footprint,
            cpuTimeNanoseconds: nanoseconds(fromMachTicks: ticks),
            threadCount: Libproc.threadCount(of: pid),
            takenAtNanoseconds: clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        )
    }

    /// `rusage_info` CPU times are Mach absolute time units: 1:1 with nanoseconds on Intel, 125/3 on Apple silicon.
    static func nanoseconds(fromMachTicks ticks: UInt64) -> UInt64 {
        let (numer, denom) = timebase
        guard denom != 0 else { return ticks }
        let product = ticks.multipliedFullWidth(by: UInt64(numer))
        return UInt64(denom).dividingFullWidth(product).quotient
    }

    private static let timebase: (UInt32, UInt32) = {
        var info = mach_timebase_info()
        mach_timebase_info(&info)
        return (info.numer, info.denom)
    }()
}
