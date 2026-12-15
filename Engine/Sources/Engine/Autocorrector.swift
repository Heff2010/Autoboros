import Foundation

/// Settings the host app can change.
public struct AutocorrectSettings: Equatable, Sendable {
    public var enabled = true
    /// Real words that may still be corrected, because their apostrophe form
    /// is far more likely ("cant" -> "can't"). Lowercase.
    public var correctableRealWords: Set<String> = ["cant", "wont", "im", "ive"]
    /// Go back and fix an earlier word once later words make it clearer.
    /// iOS 7 appears to have done this. Off, and not built yet: kept here so
    /// it can be added behind this switch.
    public var changeEarlierWords = false

    public init() {}
}

/// Remembers corrections the user undid, so they are not made again.
/// The keyboard persists these in its own container.
public protocol RejectionStore: AnyObject {
    func isRejected(_ typedKey: String) -> Bool
    func addRejection(_ typedKey: String)
}

public final class InMemoryRejectionStore: RejectionStore {
    public private(set) var rejected: Set<String>
    public init(_ rejected: Set<String> = []) { self.rejected = rejected }
    public func isRejected(_ typedKey: String) -> Bool { rejected.contains(typedKey) }
    public func addRejection(_ typedKey: String) { rejected.insert(typedKey) }
}

/// A word to replace, and what to replace it with.
public struct Correction: Equatable, Sendable {
    public let original: String
    public let replacement: String
}

/// Applies the behavior rules on top of the search.
public final class Autocorrector {
    public let corrector: Corrector
    public var settings: AutocorrectSettings
    public let rejections: RejectionStore

    public init(corrector: Corrector, settings: AutocorrectSettings = .init(), rejections: RejectionStore = InMemoryRejectionStore()) {
        self.corrector = corrector
        self.settings = settings
        self.rejections = rejections
    }

    /// Characters that end a word and trigger a correction. Apostrophes are
    /// part of words.
    public static func endsWord(_ character: Character) -> Bool {
        if character == "'" || character == "\u{2019}" { return false }
        return character.isWhitespace || character.isPunctuation || character.isSymbol
    }

    /// The correction for a finished word, or nil to leave it alone.
    public func correction(for taps: [Tap]) -> Correction? {
        guard settings.enabled, !taps.isEmpty else { return nil }
        let original = String(taps.map(\.character))
        let key = original.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        if rejections.isRejected(key) { return nil }

        var excluding: Set<String> = []
        if corrector.lexicon.word(forKey: key) != nil {
            guard settings.correctableRealWords.contains(key) else { return nil }
            excluding.insert(key)
        }
        guard let best = corrector.bestCandidate(for: taps, excluding: excluding) else { return nil }
        let replacement = Self.matchCase(of: original, to: best.word.text)
        return replacement == original ? nil : Correction(original: original, replacement: replacement)
    }

    /// Keeps the user's capitalization: all caps stays all caps, a capital
    /// first letter stays capital. Words the dictionary capitalizes ("I'm",
    /// "America") keep their capitals.
    static func matchCase(of typed: String, to word: String) -> String {
        let letters = typed.filter(\.isLetter)
        if letters.count >= 2, letters.allSatisfy(\.isUppercase) {
            return word.uppercased()
        }
        if let first = typed.first, first.isUppercase, let wordFirst = word.first {
            return wordFirst.uppercased() + word.dropFirst()
        }
        return word
    }
}
