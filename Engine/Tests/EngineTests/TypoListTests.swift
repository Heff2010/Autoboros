import XCTest
@testable import Engine

/// The typo list from CLAUDE.md, with taps at key centers. Must always pass.
final class TypoListTests: XCTestCase {
    static let corrector = Corrector(lexicon: try! Lexicon.bundled())

    static let corrections: [(typed: String, expected: String)] = [
        ("teh", "the"), ("thr", "the"), ("helo", "hello"), ("adn", "and"),
        ("becuase", "because"), ("tomorow", "tomorrow"), ("definately", "definitely"),
        ("recieve", "receive"), ("woukd", "would"), ("thsnks", "thanks"),
        ("keybosrd", "keyboard"), ("dont", "don't"), ("didnt", "didn't"),
        ("taht", "that"), ("wiht", "with"), ("freind", "friend"), ("seperate", "separate"),
        ("yiu", "you"), ("hwllo", "hello"), ("occured", "occurred"), ("untill", "until"),
        ("grest", "great"), ("peopel", "people"), ("ahve", "have"), ("whst", "what"),
    ]

    /// What the search alone would turn `typed` into.
    static func searchResult(_ typed: String) -> String {
        corrector.bestCandidate(for: KeyboardGeometry.taps(for: typed))?.word.text ?? typed
    }

    func testRequiredTypos() {
        for (typed, expected) in Self.corrections {
            XCTAssertEqual(Self.searchResult(typed), expected, "\(typed) candidates: \(Self.corrector.candidates(for: KeyboardGeometry.taps(for: typed)).map { "\($0.key) \($0.score)" })")
        }
    }

    func testNoCandidateLeavesWordAlone() {
        XCTAssertNil(Self.corrector.bestCandidate(for: KeyboardGeometry.taps(for: "xqzt")))
    }

    func testDictionaryWordFindsItself() {
        XCTAssertEqual(Self.searchResult("lol"), "lol")
        XCTAssertEqual(Self.corrector.bestCandidate(for: KeyboardGeometry.taps(for: "lol"))?.editCost, 0)
    }
}
