import Foundation
import Testing

@testable import LokalCore

@Suite("Stop detection")
struct StopDetectorTests {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    @Test("Reports a port once it has been gone for the grace period")
    func reportsAfterGrace() {
        var detector = StopDetector(gracePeriod: 4)
        #expect(detector.update(listening: [3000: "web"], at: t0).isEmpty)
        #expect(detector.update(listening: [:], at: t0 + 2).isEmpty)
        #expect(detector.update(listening: [:], at: t0 + 4).isEmpty)
        #expect(detector.update(listening: [:], at: t0 + 6) == [.init(port: 3000, label: "web")])
        // Reported once only.
        #expect(detector.update(listening: [:], at: t0 + 20).isEmpty)
    }

    @Test("A quick restart is not a stop")
    func restartBlip() {
        var detector = StopDetector(gracePeriod: 4)
        _ = detector.update(listening: [5173: "vite"], at: t0)
        _ = detector.update(listening: [:], at: t0 + 2)
        _ = detector.update(listening: [5173: "vite"], at: t0 + 4)
        #expect(detector.update(listening: [:], at: t0 + 6).isEmpty)
        #expect(detector.update(listening: [:], at: t0 + 8).isEmpty)
        #expect(detector.update(listening: [:], at: t0 + 10).count == 1)
    }

    @Test("Needs two scans even when the first gap is long")
    func twoScans() {
        var detector = StopDetector(gracePeriod: 4)
        _ = detector.update(listening: [3000: "web"], at: t0)
        #expect(detector.update(listening: [:], at: t0 + 30).isEmpty)
        #expect(detector.update(listening: [:], at: t0 + 35).count == 1)
    }

    @Test("Ports never seen up are not reported; forgotten ports are dropped")
    func forget() {
        var detector = StopDetector(gracePeriod: 1)
        _ = detector.update(listening: [3000: "web", 4000: "api"], at: t0)
        detector.forget(3000)
        _ = detector.update(listening: [:], at: t0 + 1)
        #expect(detector.update(listening: [:], at: t0 + 3) == [.init(port: 4000, label: "api")])
    }

    @Test("Uses the most recent label")
    func latestLabel() {
        var detector = StopDetector(gracePeriod: 1)
        _ = detector.update(listening: [3000: "node"], at: t0)
        _ = detector.update(listening: [3000: "web"], at: t0 + 1)
        _ = detector.update(listening: [:], at: t0 + 2)
        #expect(detector.update(listening: [:], at: t0 + 3).first?.label == "web")
    }
}
