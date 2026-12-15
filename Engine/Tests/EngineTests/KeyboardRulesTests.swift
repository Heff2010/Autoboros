import XCTest
@testable import Engine

final class KeyboardRulesTests: XCTestCase {
    func testSentenceCapitals() {
        let cap = { TextRules.shouldCapitalize(before: $0, mode: .sentences) }
        XCTAssertTrue(cap(nil))
        XCTAssertTrue(cap(""))
        XCTAssertTrue(cap("Hello. "))
        XCTAssertTrue(cap("Really?  "))
        XCTAssertTrue(cap("Wow! "))
        XCTAssertTrue(cap("He said \"hi.\" "))
        XCTAssertTrue(cap("line one\n"))
        XCTAssertTrue(cap("   "))
        XCTAssertFalse(cap("Hello"))
        XCTAssertFalse(cap("Hello "))
        XCTAssertFalse(cap("Hello."))
        XCTAssertFalse(cap("one, "))
    }

    func testOtherCapitalModes() {
        XCTAssertFalse(TextRules.shouldCapitalize(before: "", mode: .none))
        XCTAssertTrue(TextRules.shouldCapitalize(before: "abc", mode: .allCharacters))
        XCTAssertTrue(TextRules.shouldCapitalize(before: "New ", mode: .words))
        XCTAssertFalse(TextRules.shouldCapitalize(before: "New", mode: .words))
    }

    func testDoubleSpacePeriod() {
        XCTAssertTrue(TextRules.shouldInsertPeriod(before: "hello "))
        XCTAssertTrue(TextRules.shouldInsertPeriod(before: "at 5 "))
        XCTAssertTrue(TextRules.shouldInsertPeriod(before: "(really) "))
        XCTAssertFalse(TextRules.shouldInsertPeriod(before: "hello"))
        XCTAssertFalse(TextRules.shouldInsertPeriod(before: " "))
        XCTAssertFalse(TextRules.shouldInsertPeriod(before: "hello. "))
        XCTAssertFalse(TextRules.shouldInsertPeriod(before: "hello  "))
        XCTAssertFalse(TextRules.shouldInsertPeriod(before: nil))
    }

    func testShift() {
        var shift = ShiftState()
        XCTAssertEqual(shift.mode, .off)
        shift.tap(at: 0)
        XCTAssertEqual(shift.mode, .on)
        shift.letterTyped()
        XCTAssertEqual(shift.mode, .off)
        shift.tap(at: 1)
        shift.tap(at: 2)
        XCTAssertEqual(shift.mode, .off, "slow taps toggle")
    }

    func testCapsLock() {
        var shift = ShiftState()
        shift.tap(at: 0)
        shift.tap(at: 0.2)
        XCTAssertEqual(shift.mode, .locked)
        shift.letterTyped()
        shift.setAutomatic(false)
        XCTAssertEqual(shift.mode, .locked, "caps lock survives letters and automatic capitals")
        shift.tap(at: 5)
        XCTAssertEqual(shift.mode, .off)
    }

    func testDoubleTapFromAutomaticCapital() {
        var shift = ShiftState()
        shift.setAutomatic(true)
        shift.tap(at: 0)
        XCTAssertEqual(shift.mode, .off)
        shift.tap(at: 0.1)
        XCTAssertEqual(shift.mode, .locked)
    }

    func testFileRejectionStorePersists() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("rejections.txt")
        let store = FileRejectionStore(url: url)
        XCTAssertFalse(store.isRejected("teh"))
        store.addRejection("teh")
        XCTAssertTrue(store.isRejected("teh"))
        XCTAssertTrue(FileRejectionStore(url: url).isRejected("teh"))
    }
}
