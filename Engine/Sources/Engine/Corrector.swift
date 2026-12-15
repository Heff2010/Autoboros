import Foundation

/// A dictionary word the typed letters could have meant.
public struct Candidate: Equatable, Sendable {
    /// Lowercase dictionary key, e.g. "i'm".
    public let key: String
    /// Display spelling and frequency, e.g. "I'm".
    public let word: Lexicon.Word
    /// Weighted edit distance from what was typed.
    public let editCost: Double
    /// Ranking score: `editCost + frequencyWeight x (frequencyCeiling - zipf)`. Lower is better.
    public let score: Double
}

/// Weighted Wagner-Fischer search over the dictionary trie.
///
/// The edit table is filled one row per trie level: row `d` holds the cost of
/// turning the first `i` typed letters into the trie path of length `d`.
/// Damerau transpositions look two rows back, so a branch is dropped only when
/// the lowest value in both its current and previous rows is over the limit
/// (the previous row counted with the transposition cost added, since that is
/// the only way it can still be used).
/// Safe to call from any thread.
public final class Corrector: Sendable {
    public let lexicon: Lexicon
    public let costs: CorrectionCosts

    public init(lexicon: Lexicon, costs: CorrectionCosts = .standard) {
        self.lexicon = lexicon
        self.costs = costs
    }

    /// The best-ranked word within the edit limit, or nil if there is none.
    /// `excluding` lists lowercase keys that must not be returned.
    public func bestCandidate(for taps: [Tap], excluding: Set<String> = []) -> Candidate? {
        candidates(for: taps, maxCount: 1, excluding: excluding).first
    }

    /// Up to `maxCount` words within the edit limit, best first.
    public func candidates(for taps: [Tap], maxCount: Int = 5, excluding: Set<String> = []) -> [Candidate] {
        guard !taps.isEmpty, taps.count <= costs.maxWordLength, maxCount > 0 else { return [] }
        var typed = [UInt8]()
        typed.reserveCapacity(taps.count)
        for tap in taps {
            guard let code = Search.code(for: tap.character) else { return [] }
            typed.append(code)
        }
        return lexicon.withTrie { trie in
            let search = Search(trie: trie, typed: typed, points: taps.map(\.point), costs: costs,
                                maxCount: maxCount, excluding: excluding)
            search.run()
            return search.results.map { found in
                let word = trie.word(found.index)
                return Candidate(key: found.key, word: word, editCost: found.cost, score: found.score)
            }
        }
    }
}

/// One search. Letters are coded 0-25 for a-z and 26 for the apostrophe.
private final class Search {
    static let apostrophe: UInt8 = 26
    static let alphabet = 27

    static func code(for character: Character) -> UInt8? {
        if character == "'" || character == "\u{2019}" { return apostrophe }
        guard let ascii = character.asciiValue else { return nil }
        switch ascii {
        case UInt8(ascii: "a")...UInt8(ascii: "z"): return ascii - UInt8(ascii: "a")
        case UInt8(ascii: "A")...UInt8(ascii: "Z"): return ascii - UInt8(ascii: "A")
        default: return nil
        }
    }

    static func code(forTrieLetter byte: UInt8) -> UInt8 {
        byte == UInt8(ascii: "'") ? apostrophe : byte - UInt8(ascii: "a")
    }

    struct Found {
        var key: String
        var index: UInt32
        var cost: Double
        var score: Double
    }

    let trie: Trie
    let typed: [UInt8]
    let n: Int
    let width: Int
    let limit: Double
    let costs: CorrectionCosts
    let maxCount: Int
    let excluding: Set<String>

    /// substitution[i * alphabet + c]: cost of typed letter i standing for letter c.
    var substitution: [Double]
    /// extra[i]: cost of typed letter i being a stray.
    var extra: [Double]
    /// rows[d * width + i], one row per trie depth.
    var rows: [Double]
    var rowMins: [Double]
    var path: [UInt8]
    var results: [Found] = []

    init(trie: Trie, typed: [UInt8], points: [KeyPoint?], costs: CorrectionCosts, maxCount: Int, excluding: Set<String>) {
        self.trie = trie
        self.typed = typed
        self.costs = costs
        self.maxCount = maxCount
        self.excluding = excluding
        n = typed.count
        width = n + 1
        limit = costs.editLimit(forLength: n)

        substitution = [Double](repeating: costs.substitutionMax, count: n * Self.alphabet)
        for i in 0..<n {
            let point = points[i] ?? (typed[i] < 26 ? KeyboardGeometry.centers[Int(typed[i])] : nil)
            for c in 0..<26 {
                if let point {
                    let d2 = point.distanceSquared(to: KeyboardGeometry.centers[c])
                    substitution[i * Self.alphabet + c] = min(costs.substitutionMax, costs.substitutionScale * d2)
                }
            }
            if typed[i] == Self.apostrophe { substitution[i * Self.alphabet + Int(Self.apostrophe)] = 0 }
        }

        extra = (0..<n).map { i in
            i > 0 && typed[i] == typed[i - 1] ? costs.repeatedLetter : costs.missedOrExtra
        }

        // Longest path worth exploring: every extra dictionary letter costs at
        // least the cheapest "missed" cost.
        let cheapest = min(costs.missedApostrophe, costs.repeatedLetter, costs.missedOrExtra)
        let maxDepth = n + Int(limit / cheapest) + 1
        rows = [Double](repeating: 0, count: (maxDepth + 1) * width)
        rowMins = [Double](repeating: 0, count: maxDepth + 1)
        path = [UInt8](repeating: 0, count: maxDepth + 1)

        var total = 0.0
        for i in 1...n {
            total += extra[i - 1]
            rows[i] = total
        }
        rowMins[0] = 0
    }

    func run() {
        visitChildren(of: 0, depth: 0)
    }

    private func missed(_ c: UInt8, after previous: UInt8?) -> Double {
        if c == Self.apostrophe { return costs.missedApostrophe }
        if c == previous { return costs.repeatedLetter }
        return costs.missedOrExtra
    }

    /// Fills row depth+1 for each child of `node` (whose row is `depth`).
    private func visitChildren(of node: UInt32, depth: Int) {
        let d = depth + 1
        guard d < rowMins.count else { return }
        let first = trie.firstChild(node)
        let count = trie.childCount(node)
        let previous: UInt8? = depth > 0 ? path[depth - 1] : nil
        let row = depth * width
        let next = d * width
        let back = (depth - 1) * width

        for k in 0..<UInt32(count) {
            let child = first + k
            let c = Self.code(forTrieLetter: trie.letter(child))
            path[depth] = c
            let skip = missed(c, after: previous)

            var lowest = rows[row] + skip
            rows[next] = lowest
            let transposable = previous != nil && c != previous!
            rows.withUnsafeMutableBufferPointer { r in
                substitution.withUnsafeBufferPointer { sub in
                    extra.withUnsafeBufferPointer { ext in
                        typed.withUnsafeBufferPointer { t in
                            let r = r.baseAddress!, sub = sub.baseAddress! + Int(c), ext = ext.baseAddress!, t = t.baseAddress!
                            var left = lowest
                            for i in 1...n {
                                var v = r[row + i - 1] + sub[(i - 1) * Self.alphabet]
                                let up = r[row + i] + skip
                                if up < v { v = up }
                                let side = left + ext[i - 1]
                                if side < v { v = side }
                                if transposable, i >= 2, t[i - 1] == previous!, t[i - 2] == c {
                                    let swap = r[back + i - 2] + costs.transposition
                                    if swap < v { v = swap }
                                }
                                r[next + i] = v
                                left = v
                                if v < lowest { lowest = v }
                            }
                        }
                    }
                }
            }
            rowMins[d] = lowest

            let index = trie.wordIndex(child)
            if index != Lexicon.noWord, rows[next + n] <= limit {
                consider(index: index, depth: d, cost: rows[next + n])
            }
            // A transposition can still reach back to this node's parent row.
            if lowest <= limit || rowMins[depth] + costs.transposition <= limit {
                visitChildren(of: child, depth: d)
            }
        }
    }

    private func consider(index: UInt32, depth: Int, cost: Double) {
        let score = cost + costs.frequencyWeight * (costs.frequencyCeiling - trie.zipf(index))
        if results.count == maxCount, let worst = results.last, score >= worst.score { return }
        let key = String(decoding: path[0..<depth].map { $0 == Self.apostrophe ? UInt8(ascii: "'") : $0 + UInt8(ascii: "a") }, as: UTF8.self)
        if excluding.contains(key) { return }
        let found = Found(key: key, index: index, cost: cost, score: score)
        let at = results.firstIndex { score < $0.score || (score == $0.score && key < $0.key) } ?? results.count
        results.insert(found, at: at)
        if results.count > maxCount { results.removeLast() }
    }
}
