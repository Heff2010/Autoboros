import Foundation

/// Settings the host app can change.
public struct AutocorrectSettings: Equatable, Sendable {
    public var enabled = true
    /// How sure the engine must be before it replaces a word. Android's
    /// "Modest" setting, its default, is 0.185. "Aggressive" is 0.067.
    public var threshold: Float = 0.185
    /// Dictionary shortcuts that are left alone even though Android would
    /// always apply them, because the typed word is a real word too. Lowercase.
    public var ignoredShortcuts: Set<String> = ["ill", "id"]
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

/// Decides whether to replace a finished word, following Android's
/// auto-correction rules (LatinIME's Suggest.java) plus ours: undo is
/// remembered, and "ill" and "id" stay as typed.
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
        if rejections.isRejected(key) || Lexicon.handKeptWords.contains(key) { return nil }

        // Android never auto-corrects words with digits or with more than
        // one capital letter: those were typed with care.
        if original.contains(where: \.isNumber) { return nil }
        if original.filter(\.isUppercase).count > 1 { return nil }

        // Trailing apostrophes are kept and left out of the search.
        let trailingQuotes = original.reversed().prefix { $0 == "'" || $0 == "\u{2019}" }.count
        let consideredTaps = Array(taps.dropLast(trailingQuotes))
        guard !consideredTaps.isEmpty else { return nil }
        let considered = String(consideredTaps.map(\.character))
        let suffix = String(original.suffix(trailingQuotes))

        var suggestions = corrector.suggestions(for: consideredTaps)
        if settings.ignoredShortcuts.contains(key) {
            suggestions.removeAll { $0.kind == .whitelist }
        }
        guard let first = suggestions.first else { return nil }

        // Suggestions as they would be inserted, in the user's capitals.
        let shown = suggestions.map { Self.matchCase(of: considered, to: $0.word) + suffix }
        let typedIsSuggested = shown.contains(original)
            || corrector.lexicon.contains(considered)
            || corrector.lexicon.contains(considered.lowercased())

        // A real word is only replaced by a whitelisted shortcut ("cant").
        let isWhitelisted = first.kind == .whitelist
        let allowed = isWhitelisted || (considered.count > 1 && !typedIsSuggested)
        guard allowed, first.kind != .shortcut else { return nil }
        guard isWhitelisted
            || (first.isAppropriateForAutoCorrection && first.normalizedScore >= settings.threshold)
        else { return nil }
        // Android only auto-corrects to two words in some languages.
        guard !first.word.contains(" ") else { return nil }

        let replacement = shown[0]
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
