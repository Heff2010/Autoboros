import XCTest
@testable import Engine

/// Simulated sloppy typing with a fixed seed. Taps land around the intended
/// key centers with random scatter, plus the odd swapped, dropped or doubled
/// letter. The score is how many words come out right.
///
/// A cost change must not lower the score. If a change raises it, raise
/// `baseline` to the new score in the same commit.
final class SloppyTypingTests: XCTestCase {
    static let baseline = 836
    static let seed: UInt64 = 20_261_215
    static let rounds = 3

    static let words = """
        the and for that you with this was are have not but from your all his they one can will just like \
        about out what has when more were who had their there her which time get been would she new people \
        how some also them now other its our than good only after first him into know see two make over \
        think any then could back these want because well said way most much very where even should may \
        here need really did right work year years being day too going before off why made still take got \
        many never those life say world down great through last while best such love man home long look \
        something use same used both every come part state three around between always better find help \
        high little old since another does own things under during game thing give house place school again \
        returned choice sport started gonna realized land knowing absolute question alcohol manager book \
        held survey terrible fun stock price powers community object usually author engineer yards \
        light nearby degrees assistant anyone happens history tend forward showed vice oil original \
        ban worry creation married dead stronger brilliant provided farm position academic police \
        importance late detailed fair worried empty bodies previously studio shoes tough types telling \
        ended study earned whom switch stores negative hoping location expressed non park granted \
        army handle cover examples young son yard deliver photos cast marketing constantly zero rice \
        candidate act goes advice taxes red special bus panel artists claims web dinner men listening \
        completed success paint longer scored ask announced library fast senior decisions chance \
        internet keeps assume camera cannot honor category cell policies length forever bar code \
        clear note considered families growing public votes response programs politics please add
        """.split(separator: " ").map(String.init)

    /// SplitMix64: small, fast and identical on every platform.
    struct Random {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
        /// Uniform in [0, 1).
        mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
        mutating func below(_ n: Int) -> Int { Int(next() % UInt64(n)) }
        /// Roughly normal with mean 0 and standard deviation 1, using only
        /// arithmetic so results don't depend on the platform's math library.
        mutating func normal() -> Double {
            (unit() + unit() + unit() + unit() - 2) * 1.7320508075688772
        }
    }

    /// Types `word` sloppily and returns the taps.
    static func sloppyTaps(for word: String, random: inout Random) -> [Tap] {
        var letters = Array(word)
        let roll = random.unit()
        if roll < 0.05, letters.count >= 2 {
            let i = random.below(letters.count - 1)
            letters.swapAt(i, i + 1)
        } else if roll < 0.09, letters.count >= 3 {
            letters.remove(at: random.below(letters.count))
        } else if roll < 0.13 {
            let i = random.below(letters.count)
            letters.insert(letters[i], at: i)
        }
        return letters.map { letter in
            let center = KeyboardGeometry.center(of: letter)!
            let point = KeyPoint(x: center.x + 0.25 * random.normal(), y: center.y + 0.22 * random.normal())
            return Tap(KeyboardGeometry.nearestLetter(to: point), at: point)
        }
    }

    func testSloppyTypingScore() {
        let corrector = TypoListTests.corrector
        var random = Random(state: Self.seed)
        var right = 0, total = 0, typedRight = 0
        var misses: [String] = []
        for _ in 0..<Self.rounds {
            for word in Self.words {
                let taps = Self.sloppyTaps(for: word, random: &random)
                let typed = String(taps.map(\.character))
                // Real words are left alone; anything else takes the best candidate.
                let result = corrector.lexicon.contains(typed)
                    ? typed
                    : corrector.bestCandidate(for: taps)?.key ?? typed
                total += 1
                if typed == word { typedRight += 1 }
                if result == word { right += 1 } else if misses.count < 40 { misses.append("\(typed)>\(result) (\(word))") }
            }
        }
        print("Sloppy typing: \(right)/\(total) right after correction, \(typedRight)/\(total) as typed")
        print("Some misses: \(misses.joined(separator: ", "))")
        XCTAssertGreaterThanOrEqual(right, Self.baseline, "A cost change lowered the sloppy-typing score")
    }
}
