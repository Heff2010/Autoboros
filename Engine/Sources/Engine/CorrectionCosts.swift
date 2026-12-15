import Foundation

/// Every tunable number in the correction search, in one place.
/// Starting values come from CLAUDE.md. A change here must not lower the
/// sloppy-typing test's score.
public struct CorrectionCosts: Equatable, Sendable {
    /// Swap a letter: scale x (distance from tap to target key center)^2.
    public var substitutionScale = 0.6
    /// Swap a letter: the most it can cost.
    public var substitutionMax = 1.0
    /// A missed or extra letter.
    public var missedOrExtra = 0.9
    /// A missed or extra letter that repeats the one before it ("tomorow", "untill").
    public var repeatedLetter = 0.4
    /// A missed apostrophe ("dont").
    public var missedApostrophe = 0.1
    /// Two neighboring letters reversed ("teh").
    public var transposition = 0.6
    /// Ranking: score = edit cost + frequencyWeight x (frequencyCeiling - zipf).
    public var frequencyWeight = 0.1
    public var frequencyCeiling = 8.0
    /// Longest word the search will try, to bound work on pasted junk.
    public var maxWordLength = 32

    public init() {}

    public static let standard = CorrectionCosts()

    /// The most a correction may cost for a typed word of this length.
    public func editLimit(forLength length: Int) -> Double {
        switch length {
        case ...2: return 0.7
        case 3...4: return 1.0
        case 5...7: return 1.6
        default: return 2.0
        }
    }
}
