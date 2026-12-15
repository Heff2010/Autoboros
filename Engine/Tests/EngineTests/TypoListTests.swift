import XCTest
@testable import Engine

/// The typo list from CLAUDE.md, with taps at key centers. Must always pass.
final class TypoListTests: XCTestCase {
    static let corrector = Corrector(lexicon: try! Lexicon.bundled())
    nonisolated(unsafe) static let autocorrector = Autocorrector(corrector: corrector)

    static let corrections: [(typed: String, expected: String)] = [
        ("teh", "the"), ("thr", "the"), ("adn", "and"),
        ("becuase", "because"), ("tomorow", "tomorrow"), ("definately", "definitely"),
        ("recieve", "receive"), ("woukd", "would"), ("thsnks", "thanks"),
        ("keybosrd", "keyboard"), ("dont", "don't"), ("didnt", "didn't"),
        ("taht", "that"), ("wiht", "with"), ("freind", "friend"), ("seperate", "separate"),
        ("yiu", "you"), ("hwllo", "hello"), ("occured", "occurred"), ("untill", "until"),
        ("grest", "great"), ("peopel", "people"), ("ahve", "have"), ("whst", "what"),
    ]

    /// Where Android's engine disagrees with the list in CLAUDE.md. These are
    /// checked so that any change in them is noticed.
    static let androidDifferences: [(typed: String, android: String)] = [
        ("helo", "help"),
    ]

    /// What auto-correction turns `typed` into.
    static func corrected(_ typed: String) -> String {
        autocorrector.correction(for: KeyboardGeometry.taps(for: typed))?.replacement ?? typed
    }

    static func describe(_ typed: String) -> String {
        corrector.suggestions(for: KeyboardGeometry.taps(for: typed)).prefix(5)
            .map { "\($0.word) \($0.score) \(String(format: "%.3f", $0.normalizedScore))" }
            .joined(separator: ", ")
    }

    func testRequiredTypos() {
        for (typed, expected) in Self.corrections {
            XCTAssertEqual(Self.corrected(typed), expected, "\(typed) suggestions: \(Self.describe(typed))")
        }
    }

    func testKnownAndroidDifferences() {
        for (typed, android) in Self.androidDifferences {
            XCTAssertEqual(Self.corrected(typed), android, "\(typed) suggestions: \(Self.describe(typed))")
        }
    }

    func testNonsenseIsLeftAlone() {
        XCTAssertEqual(Self.corrected("xqzt"), "xqzt", Self.describe("xqzt"))
        XCTAssertEqual(Self.corrected("lol"), "lol", Self.describe("lol"))
    }

    func testDictionaryWordIsSuggested() {
        XCTAssertEqual(Self.corrector.suggestions(for: KeyboardGeometry.taps(for: "hello")).first?.word, "hello")
    }
}
