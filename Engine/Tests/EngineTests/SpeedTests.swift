import XCTest
@testable import Engine

/// PLAN.md: a correction takes under 10 ms.
///
/// The keyboard ships optimized, so the 10 ms limit applies to release builds
/// (`swift test -c release`, which CI runs). Unoptimized debug builds are about
/// ten times slower, so they only check for a blow-up.
final class SpeedTests: XCTestCase {
    #if DEBUG
    static let limitMs = 100.0
    #else
    static let limitMs = 10.0
    #endif

    func testCorrectionIsFast() {
        let corrector = TypoListTests.corrector
        let words = TypoListTests.corrections.map(\.typed)
            + ["xqzt", "lol", "a", "internationalization", "abcdefghijkl", "qqqqqqqqqqqqqqqqqqqq"]
        _ = corrector.bestCandidate(for: KeyboardGeometry.taps(for: "warmup"))
        var slowest = (word: "", ms: 0.0)
        for word in words {
            let taps = KeyboardGeometry.taps(for: word)
            let start = DispatchTime.now().uptimeNanoseconds
            _ = corrector.bestCandidate(for: taps)
            let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
            if ms > slowest.ms { slowest = (word, ms) }
        }
        print("Slowest correction: \(slowest.word) \(String(format: "%.2f", slowest.ms)) ms (limit \(Self.limitMs) ms)")
        XCTAssertLessThan(slowest.ms, Self.limitMs, "slowest: \(slowest.word)")
    }
}
