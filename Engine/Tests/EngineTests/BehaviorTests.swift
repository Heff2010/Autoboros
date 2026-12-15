import XCTest
@testable import Engine

final class BehaviorTests: XCTestCase {
    func makeAutocorrector(_ settings: AutocorrectSettings = .init()) -> Autocorrector {
        Autocorrector(corrector: TypoListTests.corrector, settings: settings)
    }

    func corrected(_ typed: String, _ autocorrector: Autocorrector? = nil) -> String {
        let autocorrector = autocorrector ?? makeAutocorrector()
        return autocorrector.correction(for: KeyboardGeometry.taps(for: typed))?.replacement ?? typed
    }

    /// Types `text` key by key at key centers and returns the field's contents.
    func type(_ text: String, into session: TypingSession, field: inout String) {
        for character in text {
            let edits = character == "⌫"
                ? session.backspace()
                : session.type(character, at: KeyboardGeometry.center(of: character))
            apply(edits, to: &field)
        }
    }

    func apply(_ edits: [TextEdit], to field: inout String) {
        for edit in edits {
            switch edit {
            case .deleteBackward(let n): field.removeLast(min(n, field.count))
            case .insert(let s): field += s
            }
        }
    }

    // Rule 2: never change a real word, except Android's shortcuts such as
    // cant and wont. ill and id stay as typed.
    func testRealWordsAreLeftAlone() {
        for word in ["its", "were", "well", "ill", "id", "lol", "ok", "form", "cat"] {
            XCTAssertEqual(corrected(word), word)
        }
    }

    func testApostropheExceptions() {
        XCTAssertEqual(corrected("cant"), "can't")
        XCTAssertEqual(corrected("wont"), "won't")
        XCTAssertEqual(corrected("im"), "I'm")
        XCTAssertEqual(corrected("ive"), "I've")
    }

    // Rule 3: nothing under the limit leaves the text alone.
    func testNoCandidateLeavesTextAlone() {
        XCTAssertNil(makeAutocorrector().correction(for: KeyboardGeometry.taps(for: "xqzt")))
    }

    // Rule 5: keep the user's capitalization.
    func testKeepsCapitalization() {
        XCTAssertEqual(corrected("Teh"), "The")
        // Android leaves words with two or more capitals alone.
        XCTAssertEqual(corrected("TEH"), "TEH")
        XCTAssertEqual(corrected("Dont"), "Don't")
        XCTAssertEqual(corrected("Becuase"), "Because")
        XCTAssertEqual(corrected("im"), "I'm")
        XCTAssertEqual(Autocorrector.matchCase(of: "amercia", to: "America"), "America")
    }

    func testDisabled() {
        var settings = AutocorrectSettings()
        settings.enabled = false
        XCTAssertEqual(corrected("teh", makeAutocorrector(settings)), "teh")
    }

    func testEarlierWordsOffByDefault() {
        XCTAssertFalse(AutocorrectSettings().changeEarlierWords)
    }

    // Rule 1: correct only when a space or punctuation ends the word.
    func testCorrectsOnlyAtWordEnd() {
        let session = TypingSession(autocorrector: makeAutocorrector())
        var field = ""
        type("teh", into: session, field: &field)
        XCTAssertEqual(field, "teh")
        type(" ", into: session, field: &field)
        XCTAssertEqual(field, "the ")
        type("adn,", into: session, field: &field)
        XCTAssertEqual(field, "the and,")
        type(" dont.", into: session, field: &field)
        XCTAssertEqual(field, "the and, don't.")
    }

    func testApostropheIsPartOfTheWord() {
        XCTAssertFalse(Autocorrector.endsWord("'"))
        XCTAssertTrue(Autocorrector.endsWord(" "))
        XCTAssertTrue(Autocorrector.endsWord("?"))
    }

    // Rule 4: backspace right after a correction restores the typed word,
    // and the rejection is remembered.
    func testBackspaceUndoesAndRemembers() {
        let autocorrector = makeAutocorrector()
        let session = TypingSession(autocorrector: autocorrector)
        var field = ""
        type("teh ", into: session, field: &field)
        XCTAssertEqual(field, "the ")
        type("⌫", into: session, field: &field)
        XCTAssertEqual(field, "teh")
        XCTAssertTrue(autocorrector.rejections.isRejected("teh"))
        type(" ", into: session, field: &field)
        XCTAssertEqual(field, "teh ")
        // Later, the same word is still left alone.
        type("teh ", into: session, field: &field)
        XCTAssertEqual(field, "teh teh ")
        // Other typos still get corrected.
        type("adn ", into: session, field: &field)
        XCTAssertEqual(field, "teh teh and ")
    }

    func testBackspaceAfterOtherTypingIsNormal() {
        let session = TypingSession(autocorrector: makeAutocorrector())
        var field = ""
        type("teh x⌫", into: session, field: &field)
        XCTAssertEqual(field, "the ")
        type("freind⌫⌫nd ", into: session, field: &field)
        XCTAssertEqual(field, "the friend ")
    }

    func testUndoneWordCanBeContinued() {
        let session = TypingSession(autocorrector: makeAutocorrector())
        var field = ""
        type("thr ⌫ee ", into: session, field: &field)
        XCTAssertEqual(field, "three ")
    }
}
