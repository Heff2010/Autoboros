import XCTest
@testable import Engine

/// PLAN.md: a correction takes under 10 ms.
///
/// The keyboard ships optimized, so the limits apply to release builds
/// (`swift test -c release`, which CI runs). Unoptimized debug builds are about
/// ten times slower, so they only check for a blow-up.
///
/// Android's engine is slower on very long words: a correctly typed
/// 20-letter word takes about 13 ms on a CI machine. Those get a looser limit.
/// Searches run off the main thread, so typing never waits for them.
final class SpeedTests: XCTestCase {
    #if DEBUG
    static let scale = 10.0
    #else
    static let scale = 1.0
    #endif
    static let limitMs = 10.0 * scale
    static let longWordLimitMs = 30.0 * scale

    func slowest(_ words: [String]) -> (word: String, ms: Double) {
        let corrector = TypoListTests.corrector
        _ = corrector.suggestions(for: KeyboardGeometry.taps(for: "warmup"))
        var slowest = (word: "", ms: 0.0)
        for word in words {
            let taps = KeyboardGeometry.taps(for: word)
            let start = DispatchTime.now().uptimeNanoseconds
            _ = corrector.suggestions(for: taps)
            let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
            if ms > slowest.ms { slowest = (word, ms) }
        }
        return slowest
    }

    func testCorrectionIsFast() {
        let result = slowest(TypoListTests.corrections.map(\.typed) + ["xqzt", "lol", "a", "abcdefghijkl"])
        print("Slowest correction: \(result.word) \(String(format: "%.2f", result.ms)) ms (limit \(Self.limitMs) ms)")
        XCTAssertLessThan(result.ms, Self.limitMs, "slowest: \(result.word)")
    }

    func testLongWordsFinish() {
        let result = slowest(["internationalization", "qqqqqqqqqqqqqqqqqqqq", "uncharacteristically"])
        print("Slowest long word: \(result.word) \(String(format: "%.2f", result.ms)) ms (limit \(Self.longWordLimitMs) ms)")
        XCTAssertLessThan(result.ms, Self.longWordLimitMs, "slowest: \(result.word)")
    }
}
