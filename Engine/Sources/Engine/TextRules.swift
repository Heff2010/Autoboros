import Foundation

// Keyboard rules that need no UIKit, kept here so they run in the Linux tests.

/// How the text field wants capitals. Mirrors UITextAutocapitalizationType.
public enum AutoCapitalization: Sendable {
    case none, words, sentences, allCharacters
}

public enum TextRules {
    /// Whether shift should turn on by itself, given the text before the cursor.
    /// `nil` context means the field is empty or the host app hides it.
    public static func shouldCapitalize(before context: String?, mode: AutoCapitalization) -> Bool {
        let context = context ?? ""
        switch mode {
        case .none:
            return false
        case .allCharacters:
            return true
        case .words:
            return context.isEmpty || context.last!.isWhitespace
        case .sentences:
            if context.isEmpty || context.last!.isNewline { return true }
            guard context.last!.isWhitespace else { return false }
            // Skip spaces, then closing quotes and brackets: `He said "Hi." `
            var rest = Substring(context)
            while let last = rest.last, last.isWhitespace, !last.isNewline { rest = rest.dropLast() }
            if rest.isEmpty || rest.last!.isNewline { return true }
            while let last = rest.last, "\"')]}\u{201D}\u{2019}".contains(last) { rest = rest.dropLast() }
            guard let last = rest.last else { return true }
            return ".!?".contains(last)
        }
    }

    /// Whether a second space should turn the first into ". ". `context` is the
    /// text before the cursor, which already ends with the first space.
    public static func shouldInsertPeriod(before context: String?) -> Bool {
        guard let context, context.last == " " else { return false }
        let beforeSpace = context.dropLast()
        guard let last = beforeSpace.last else { return false }
        return last.isLetter || last.isNumber || "\"')\u{201D}\u{2019}".contains(last)
    }
}

/// The shift key: off, on for one letter, or caps lock.
public struct ShiftState: Equatable, Sendable {
    public enum Mode: Equatable, Sendable { case off, on, locked }

    /// Two taps closer together than this turn on caps lock.
    public static let doubleTapInterval: TimeInterval = 0.35

    public private(set) var mode: Mode = .off
    private var lastTap: TimeInterval?

    public init() {}

    public var isUppercase: Bool { mode != .off }

    /// The user tapped shift. `time` is any steadily increasing clock, in seconds.
    public mutating func tap(at time: TimeInterval) {
        if let lastTap, time - lastTap < Self.doubleTapInterval, mode != .locked {
            mode = .locked
            self.lastTap = nil
            return
        }
        mode = mode == .off ? .on : .off
        lastTap = time
    }

    /// A letter was typed: a one-letter shift turns off.
    public mutating func letterTyped() {
        if mode == .on { mode = .off }
        lastTap = nil
    }

    /// Automatic capitals. Never overrides caps lock.
    public mutating func setAutomatic(_ on: Bool) {
        guard mode != .locked else { return }
        mode = on ? .on : .off
    }
}
