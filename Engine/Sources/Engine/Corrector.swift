import Foundation
import LatinIME

/// One of the engine's suggestions for a typed word.
public struct Suggestion: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// An ordinary correction or completion.
        case correction
        /// A dictionary shortcut that always wins, such as "im" -> "I'm".
        case whitelist
        /// A dictionary shortcut that Android never auto-corrects to.
        case shortcut
        case other(Int32)
    }

    /// The word as the dictionary spells it.
    public let word: String
    public let score: Int
    public let kind: Kind
    /// The engine judged this suggestion safe to auto-correct to.
    public let isAppropriateForAutoCorrection: Bool
    /// Android's confidence score for replacing what was typed with this
    /// word. Auto-correction needs it to reach the threshold.
    public let normalizedScore: Float
}

/// Runs Android's LatinIME suggestion search on the typed letters and the
/// real touch points.
///
/// Safe to call from more than one thread: searches take turns.
public final class Corrector: @unchecked Sendable {
    public let lexicon: Lexicon
    private let keyboard: OpaquePointer
    private let session: OpaquePointer
    private let lock = NSLock()

    /// The engine works in whole pixels. A key is this many units wide.
    static let keyWidth = 100
    /// A row is this many units tall. Phone keys are about 1.4 times as tall
    /// as they are wide, counting the gaps.
    static let defaultRowHeight = 140
    let rowHeight: Int

    public convenience init(lexicon: Lexicon) {
        self.init(lexicon: lexicon, rowHeight: Self.defaultRowHeight)
    }

    init(lexicon: Lexicon, rowHeight: Int) {
        self.rowHeight = rowHeight
        self.lexicon = lexicon
        var codes: [Int32] = [], xs: [Int32] = [], ys: [Int32] = [], widths: [Int32] = [], heights: [Int32] = []
        for (row, entry) in KeyboardGeometry.rows.enumerated() {
            for (i, letter) in entry.letters.unicodeScalars.enumerated() {
                codes.append(Int32(letter.value))
                xs.append(Int32((entry.start + Double(i)) * Double(Self.keyWidth)))
                ys.append(Int32(row * rowHeight))
                widths.append(Int32(Self.keyWidth))
                heights.append(Int32(rowHeight))
            }
        }
        // Ten keys across; the space bar row below the letters is part of the
        // keyboard's area but has no letters.
        keyboard = lime_keyboard_create(
            Int32(10 * Self.keyWidth), Int32(4 * rowHeight),
            Int32(Self.keyWidth), Int32(rowHeight), Int32(codes.count),
            codes, xs, ys, widths, heights)!
        session = lime_session_create(lexicon.handle)!
    }

    deinit {
        lime_session_destroy(session)
        lime_keyboard_destroy(keyboard)
    }

    /// Suggestions for the typed word, best first. Letters are searched in
    /// lowercase; the caller restores the user's capitals.
    public func suggestions(for taps: [Tap]) -> [Suggestion] {
        guard !taps.isEmpty, taps.count <= Int(LIME_MAX_WORD_LENGTH) else { return [] }
        var codes: [Int32] = [], xs: [Int32] = [], ys: [Int32] = []
        for tap in taps {
            for scalar in String(tap.character).lowercased().unicodeScalars {
                codes.append(Int32(scalar.value))
                if let point = tap.point {
                    xs.append(Int32((point.x * Double(Self.keyWidth)).rounded()))
                    ys.append(Int32((point.y * Double(rowHeight)).rounded()))
                } else {
                    xs.append(Int32(LIME_NOT_A_COORDINATE))
                    ys.append(Int32(LIME_NOT_A_COORDINATE))
                }
            }
        }
        guard codes.count <= Int(LIME_MAX_WORD_LENGTH) else { return [] }

        let maxCount = Int(LIME_MAX_RESULTS)
        var out = [LIMESuggestion](repeating: LIMESuggestion(), count: maxCount)
        lock.lock()
        let count = Int(lime_suggest(session, keyboard, codes, xs, ys, Int32(codes.count), &out, Int32(maxCount)))
        lock.unlock()

        return out.prefix(count).map { raw in
            let wordCodes: [Int32] = withUnsafeBytes(of: raw.codePoints) { bytes in
                Array(bytes.bindMemory(to: Int32.self).prefix(Int(raw.length)))
            }
            let word = String(String.UnicodeScalarView(wordCodes.compactMap { UnicodeScalar(UInt32(bitPattern: $0)) }))
            let normalized = codes.withUnsafeBufferPointer { typed in
                wordCodes.withUnsafeBufferPointer { suggested in
                    lime_normalized_score(typed.baseAddress, Int32(typed.count), suggested.baseAddress, Int32(suggested.count), raw.score)
                }
            }
            let kind: Suggestion.Kind
            switch raw.kind & Int32(LIME_KIND_MASK) {
            case Int32(LIME_KIND_CORRECTION), Int32(LIME_KIND_COMPLETION): kind = .correction
            case Int32(LIME_KIND_WHITELIST): kind = .whitelist
            case Int32(LIME_KIND_SHORTCUT): kind = .shortcut
            case let other: kind = .other(other)
            }
            return Suggestion(
                word: word, score: Int(raw.score), kind: kind,
                isAppropriateForAutoCorrection: raw.kind & Int32(LIME_FLAG_APPROPRIATE_FOR_AUTOCORRECTION) != 0,
                normalizedScore: normalized)
        }
    }
}
