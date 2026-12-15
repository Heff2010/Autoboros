import XCTest
@testable import Engine

final class LexiconTests: XCTestCase {
    static let lexicon = TypoListTests.corrector.lexicon
    var lexicon: Lexicon { Self.lexicon }

    func testCommonWordsAndFrequencies() throws {
        let the = try XCTUnwrap(lexicon.probability(of: "the"))
        let hello = try XCTUnwrap(lexicon.probability(of: "hello"))
        XCTAssertLessThan(hello, the)
    }

    func testDictionarySpellings() {
        XCTAssertTrue(lexicon.contains("don't"))
        XCTAssertTrue(lexicon.contains("I'm"))
        XCTAssertTrue(lexicon.contains("America"))
        // The engine ignores the case of the first letter only.
        XCTAssertTrue(lexicon.contains("america"))
        XCTAssertFalse(lexicon.contains("asa"))
        XCTAssertTrue(lexicon.contains("ASA"))
    }

    /// Common misspellings must never be valid words, or they would stop
    /// being corrected.
    func testMisspellingsAreNotWords() {
        for typo in ["teh", "recieve", "definately", "seperate", "untill", "occured", "becuase", "dont", "im"] {
            XCTAssertFalse(lexicon.contains(typo), typo)
        }
    }

    func testRejectsBadFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("not-a-dictionary.dict")
        try Data("nope".utf8).write(to: url)
        XCTAssertThrowsError(try Lexicon(contentsOf: url))
        XCTAssertThrowsError(try Lexicon(contentsOf: url.appendingPathExtension("missing")))
    }
}
