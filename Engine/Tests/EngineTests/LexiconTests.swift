import XCTest
@testable import Engine

final class LexiconTests: XCTestCase {
    static let lexicon = try! Lexicon.bundled()
    var lexicon: Lexicon { Self.lexicon }

    func testLoadsBundledFile() {
        XCTAssertGreaterThan(lexicon.wordCount, 100_000)
    }

    func testCommonWordsAndFrequencies() throws {
        let the = try XCTUnwrap(lexicon.word(forKey: "the"))
        XCTAssertEqual(the.text, "the")
        XCTAssertGreaterThan(the.zipf, 7)
        let hello = try XCTUnwrap(lexicon.word(forKey: "hello"))
        XCTAssertLessThan(hello.zipf, the.zipf)
    }

    func testDisplaySpellings() {
        XCTAssertEqual(lexicon.word(forKey: "i'm")?.text, "I'm")
        XCTAssertEqual(lexicon.word(forKey: "don't")?.text, "don't")
        XCTAssertEqual(lexicon.word(forKey: "america")?.text, "America")
        XCTAssertEqual(lexicon.word(forKey: "id")?.text, "id")
    }

    func testHandKeptWords() {
        for word in ["lol", "ok", "wifi", "app"] {
            XCTAssertTrue(lexicon.contains(word), word)
        }
    }

    /// Web frequency lists contain common misspellings. They must never
    /// become valid words, or they would stop being corrected.
    func testMisspellingsAreNotWords() {
        for typo in ["teh", "recieve", "definately", "seperate", "untill", "occured", "becuase", "dont", "im"] {
            XCTAssertFalse(lexicon.contains(typo), typo)
        }
    }

    func testRejectsBadFile() {
        XCTAssertThrowsError(try Lexicon(data: Data("nope".utf8)))
    }
}
