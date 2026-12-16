import XCTest

/// Types a full message on the Autoboros keyboard in the simulator and checks
/// the corrections. CI turns the keyboard on before this runs (see
/// .github/workflows/app.yml); the test then switches to it with the globe key.
@MainActor
final class KeyboardUITests: XCTestCase {
    // A fresh handle each time: all of them point at the same app.
    var app: XCUIApplication { XCUIApplication() }

    private func key(_ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "key-\(name)").firstMatch
    }

    /// Bring up the field and make sure our keyboard, not the system one, is showing.
    private func showOurKeyboard() {
        continueAfterFailure = false
        app.launch()
        let field = app.textFields["tryField"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        if key("q").waitForExistence(timeout: 10) { return }
        for _ in 0..<6 {
            // First use of the system keyboard can show a tip sheet.
            let tip = app.buttons["Continue"]
            if tip.exists { tip.tap() }
            // The system keyboard is up: switch with its globe key.
            let globe = app.buttons["Next keyboard"]
            if globe.exists { globe.tap() }
            if key("q").waitForExistence(timeout: 5) { return }
        }
        attachScreenshot("keyboard-missing")
        XCTFail("The Autoboros keyboard did not appear. Accessibility tree:\n\(app.debugDescription)")
    }

    private func type(_ text: String) {
        for character in text {
            switch character {
            case " ": key("space").tap()
            case "⌫": key("backspace").tap()
            case "#": key("numbers").tap()
            default: key(String(character)).tap()
            }
        }
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private var fieldText: String {
        app.textFields["tryField"].value as? String ?? ""
    }

    func testTypeFullMessageWithCorrections() {
        showOurKeyboard()

        // Empty field: shift is on by itself.
        XCTAssertEqual(key("shift").value as? String, "on")

        type("teh keybosrd is grest")
        type("  ") // double space ends the sentence
        XCTAssertEqual(fieldText, "The keyboard is great. ")
        XCTAssertEqual(key("shift").value as? String, "on", "new sentence starts with a capital")

        type("dont forget my freind#, see you at #5 ") // "#" opens the numbers page
        XCTAssertEqual(fieldText, "The keyboard is great. Don't forget my friend, see you at 5 ")
        XCTAssertTrue(key("q").exists, "space returns to the letters")

        // Backspace right after a correction restores what was typed.
        type("thr ")
        XCTAssertEqual(fieldText, "The keyboard is great. Don't forget my friend, see you at 5 the ")
        type("⌫")
        XCTAssertEqual(fieldText, "The keyboard is great. Don't forget my friend, see you at 5 thr")

        attachScreenshot("full-message")
    }

    func testShiftAndCapsLock() {
        showOurKeyboard()
        let shift = key("shift")
        XCTAssertEqual(shift.value as? String, "on")
        type("a")
        XCTAssertEqual(shift.value as? String, "off", "shift turns off after one letter")
        shift.tap()
        XCTAssertEqual(shift.value as? String, "on")
        type("b")
        shift.doubleTap()
        XCTAssertEqual(shift.value as? String, "caps lock")
        type("ok")
        XCTAssertEqual(shift.value as? String, "caps lock", "caps lock stays on")
        XCTAssertEqual(fieldText, "ABOK")
        attachScreenshot("caps-lock")
    }

    /// Taps that land in the gaps between keys still type the nearest key.
    func testTapsBetweenKeys() {
        showOurKeyboard()
        // Just past the right edge of "h", in the gap before "j".
        key("h").coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: 2, dy: 0)).tap()
        // Just below "i", in the gap above "k".
        key("i").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
            .withOffset(CGVector(dx: 0, dy: 3)).tap()
        XCTAssertEqual(fieldText, "Hi")
    }
}
