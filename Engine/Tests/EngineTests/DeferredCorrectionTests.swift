import XCTest
@testable import Engine

/// The keyboard inserts the space at once and applies the correction when the
/// background search finishes. A result that arrives after another key press
/// is dropped.
final class DeferredCorrectionTests: XCTestCase {
    let worker = CorrectionWorker(autocorrector: Autocorrector(corrector: TypoListTests.corrector))

    func makeSession() -> TypingSession {
        TypingSession(autocorrector: Autocorrector(corrector: TypoListTests.corrector))
    }

    func apply(_ edits: [TextEdit], to field: inout String) {
        for edit in edits {
            switch edit {
            case .deleteBackward(let n): field.removeLast(min(n, field.count))
            case .insert(let s): field += s
            }
        }
    }

    func typeLetters(_ text: String, _ session: TypingSession, _ field: inout String) {
        for c in text {
            let (edits, pending) = session.typeDeferringCorrection(c, at: KeyboardGeometry.center(of: c))
            XCTAssertNil(pending)
            apply(edits, to: &field)
        }
    }

    func testCorrectionArrivesLater() async {
        let session = makeSession()
        var field = ""
        typeLetters("teh", session, &field)
        let (edits, pending) = session.typeDeferringCorrection(" ", at: nil)
        apply(edits, to: &field)
        XCTAssertEqual(field, "teh ")
        let p = try! XCTUnwrap(pending)
        let correction = await worker.correction(for: p.taps)
        apply(session.resolve(p, with: correction), to: &field)
        XCTAssertEqual(field, "the ")
        // Backspace still undoes it.
        apply(session.backspace(), to: &field)
        XCTAssertEqual(field, "teh")
    }

    func testStaleCorrectionIsDropped() async {
        let session = makeSession()
        var field = ""
        typeLetters("teh", session, &field)
        let (edits, pending) = session.typeDeferringCorrection(" ", at: nil)
        apply(edits, to: &field)
        typeLetters("c", session, &field)
        let correction = await worker.correction(for: pending!.taps)
        XCTAssertNotNil(correction)
        XCTAssertEqual(session.resolve(pending!, with: correction), [])
        XCTAssertEqual(field, "teh c")
    }

    func testResetDropsPendingCorrection() async {
        let session = makeSession()
        var field = ""
        typeLetters("teh", session, &field)
        let (_, pending) = session.typeDeferringCorrection(" ", at: nil)
        session.reset()
        let correction = await worker.correction(for: pending!.taps)
        XCTAssertEqual(session.resolve(pending!, with: correction), [])
    }

    func testSpaceWithNoWordHasNothingPending() {
        XCTAssertNil(makeSession().typeDeferringCorrection(" ", at: nil).pending)
    }
}

final class NumbersTests: XCTestCase {
    func testNumbersAreLeftAlone() {
        let autocorrector = Autocorrector(corrector: TypoListTests.corrector)
        for typed in ["5", "10", "2nd", "4am"] {
            XCTAssertNil(autocorrector.correction(for: KeyboardGeometry.taps(for: typed)), typed)
        }
    }
}
