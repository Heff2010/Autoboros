import Foundation

/// An edit for the keyboard to apply to the text field, in order.
public enum TextEdit: Equatable, Sendable {
    case deleteBackward(Int)
    case insert(String)
}

/// Tracks the word being typed and turns key presses into text edits.
///
/// - Corrections happen only when a word ends with a space or punctuation.
/// - Backspace right after a correction restores what was typed and records
///   the rejection, so the same word is not corrected again.
///
/// Call `reset()` when the cursor moves or the text changes from outside.
public final class TypingSession {
    public let autocorrector: Autocorrector

    private var word: [Tap] = []
    private var lastCorrection: (correction: Correction, taps: [Tap], ending: Character)?

    public init(autocorrector: Autocorrector) {
        self.autocorrector = autocorrector
    }

    /// The word typed so far.
    public var currentWord: String { String(word.map(\.character)) }

    public func reset() {
        word = []
        lastCorrection = nil
    }

    /// A character key. `point` is the real touch point, or nil for keys off
    /// the letter rows.
    public func type(_ character: Character, at point: KeyPoint?) -> [TextEdit] {
        guard Autocorrector.endsWord(character) else {
            word.append(Tap(character, at: point))
            lastCorrection = nil
            return [.insert(String(character))]
        }
        defer { word = [] }
        guard let correction = autocorrector.correction(for: word) else {
            lastCorrection = nil
            return [.insert(String(character))]
        }
        lastCorrection = (correction, word, character)
        return [
            .deleteBackward(correction.original.count),
            .insert(correction.replacement + String(character)),
        ]
    }

    public func backspace() -> [TextEdit] {
        if let last = lastCorrection {
            lastCorrection = nil
            word = last.taps
            let key = last.correction.original.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            autocorrector.rejections.addRejection(key)
            return [
                .deleteBackward(last.correction.replacement.count + 1),
                .insert(last.correction.original),
            ]
        }
        if !word.isEmpty { word.removeLast() }
        return [.deleteBackward(1)]
    }
}
