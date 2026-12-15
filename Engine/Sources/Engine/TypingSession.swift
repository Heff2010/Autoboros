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

    /// A word that has just ended and is waiting for its correction.
    /// The ending character is already in the text.
    public struct PendingWord: Equatable, Sendable {
        public let taps: [Tap]
        public let ending: Character
        let generation: Int
    }

    /// Bumped by every key press, so a correction that arrives after the
    /// user kept typing can be recognized as stale and dropped.
    private var generation = 0

    /// A character key. `point` is the real touch point, or nil for keys off
    /// the letter rows. Runs the correction search on the calling thread.
    public func type(_ character: Character, at point: KeyPoint?) -> [TextEdit] {
        let (edits, pending) = typeDeferringCorrection(character, at: point)
        guard let pending else { return edits }
        let correction = autocorrector.correction(for: pending.taps)
        return edits + resolve(pending, with: correction)
    }

    /// Like `type`, but never waits for the search. The character is inserted
    /// straight away; if it ended a word, the returned `PendingWord` should be
    /// corrected off the main thread and handed back to `resolve`.
    public func typeDeferringCorrection(_ character: Character, at point: KeyPoint?) -> (edits: [TextEdit], pending: PendingWord?) {
        generation += 1
        lastCorrection = nil
        guard Autocorrector.endsWord(character) else {
            word.append(Tap(character, at: point))
            return ([.insert(String(character))], nil)
        }
        defer { word = [] }
        let pending = word.isEmpty ? nil : PendingWord(taps: word, ending: character, generation: generation)
        return ([.insert(String(character))], pending)
    }

    /// The edits that apply a finished search. Returns no edits if the user
    /// pressed another key since the word ended, or if there is no correction.
    public func resolve(_ pending: PendingWord, with correction: Correction?) -> [TextEdit] {
        guard pending.generation == generation, let correction else { return [] }
        lastCorrection = (correction, pending.taps, pending.ending)
        return [
            .deleteBackward(correction.original.count + 1),
            .insert(correction.replacement + String(pending.ending)),
        ]
    }

    /// Something other than a key press changed the text (cursor moved, text
    /// pasted, or the keyboard rewrote a space as ". ").
    public func reset() {
        generation += 1
        word = []
        lastCorrection = nil
    }

    public func backspace() -> [TextEdit] {
        generation += 1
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
