import Foundation
import Testing

@testable import LokalCore

@Suite("Compact formatting and process sampling")
struct FormattingTests {
    @Test("Durations")
    func durations() {
        #expect(CompactFormat.duration(-5) == "0 s")
        #expect(CompactFormat.duration(42) == "42 s")
        #expect(CompactFormat.duration(5 * 60 + 9) == "5 min")
        #expect(CompactFormat.duration(3 * 3600) == "3 h")
        #expect(CompactFormat.duration(3 * 3600 + 12 * 60) == "3 h 12 min")
        #expect(CompactFormat.duration(2 * 86_400 + 4 * 3600 + 59) == "2 d 4 h")
        #expect(CompactFormat.duration(86_400) == "1 d")
    }

    @Test("Memory")
    func memory() {
        #expect(CompactFormat.memory(512) == "512 bytes")
        #expect(CompactFormat.memory(820 * 1024) == "820 KB")
        #expect(CompactFormat.memory(182 * 1024 * 1024) == "182 MB")
        #expect(CompactFormat.memory(UInt64(1.4 * 1024 * 1024 * 1024)) == "1.4 GB")
    }

    @Test("Percent and paths")
    func percentAndPath() {
        #expect(CompactFormat.percent(0.42) == "0.4%")
        #expect(CompactFormat.percent(12.3) == "12%")
        #expect(CompactFormat.path("/Users/me/Code/lokal", home: "/Users/me") == "~/Code/lokal")
        #expect(CompactFormat.path("/Users/meh/x", home: "/Users/me") == "/Users/meh/x")
        #expect(CompactFormat.path("/tmp", home: "/Users/me") == "/tmp")
    }

    @Test("CPU percent between two samples")
    func cpuPercent() {
        let a = ProcessSample(
            pid: 7, memoryBytes: 0, cpuTimeNanoseconds: 1_000_000_000, threadCount: 1, takenAtNanoseconds: 0)
        let b = ProcessSample(
            pid: 7, memoryBytes: 0, cpuTimeNanoseconds: 1_500_000_000, threadCount: 1,
            takenAtNanoseconds: 2_000_000_000)
        #expect(b.cpuPercent(since: a) == 25)
        #expect(a.cpuPercent(since: b) == nil)
        let other = ProcessSample(
            pid: 8, memoryBytes: 0, cpuTimeNanoseconds: 0, threadCount: 1, takenAtNanoseconds: 0)
        #expect(b.cpuPercent(since: other) == nil)
    }

    @Test("Samples the current process")
    func sampleSelf() throws {
        let sample = try #require(ProcessSampler.sample(getpid()))
        #expect(sample.memoryBytes > 0)
        #expect(sample.cpuTimeNanoseconds > 0)
        #expect((sample.threadCount ?? 0) >= 1)
    }
}
