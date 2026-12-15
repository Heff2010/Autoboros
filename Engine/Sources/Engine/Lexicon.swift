import Foundation

/// The read-only word list, memory-mapped from `dictionary.bin`.
///
/// Built by `Tools/build_dictionary.py`; see that script for the file format.
/// Keys are lowercase letters and apostrophes. Each word keeps a display
/// spelling ("I'm", "America") and a zipf frequency used only for ranking.
public final class Lexicon: @unchecked Sendable {
    // Immutable after init, so it is safe to share across threads.

    public struct Word: Equatable, Sendable {
        /// Spelling to show, e.g. "I'm".
        public let text: String
        /// Zipf frequency, 0 (unknown) to 8 (most common).
        public let zipf: Double
    }

    public enum LoadError: Error {
        case missingResource
        case badFormat(String)
    }

    static let noWord: UInt32 = 0xFFFF_FFFF
    static let nodeSize = 12
    static let wordSize = 8

    let data: Data
    let nodeCount: Int
    public let wordCount: Int
    let nodesOffset: Int
    let wordsOffset: Int
    let textOffset: Int

    /// The dictionary that ships with the engine.
    public static func bundled() throws -> Lexicon {
        guard let url = Bundle.module.url(forResource: "dictionary", withExtension: "bin") else {
            throw LoadError.missingResource
        }
        return try Lexicon(contentsOf: url)
    }

    public convenience init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url, options: .alwaysMapped))
    }

    public init(data: Data) throws {
        self.data = data
        guard data.count >= 32, data.prefix(4) == Data("ABDC".utf8) else {
            throw LoadError.badFormat("bad header")
        }
        func u32(_ at: Int) -> Int {
            Int(data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: at, as: UInt32.self)) })
        }
        guard u32(4) == 1 else { throw LoadError.badFormat("unknown version \(u32(4))") }
        nodeCount = u32(8)
        wordCount = u32(12)
        nodesOffset = u32(16)
        wordsOffset = u32(20)
        textOffset = u32(24)
        let textLength = u32(28)
        guard nodesOffset + nodeCount * Self.nodeSize <= data.count,
              wordsOffset + wordCount * Self.wordSize <= data.count,
              textOffset + textLength <= data.count
        else { throw LoadError.badFormat("truncated") }
    }

    /// Exact lookup. `key` must be lowercase.
    public func word(forKey key: String) -> Word? {
        data.withUnsafeBytes { raw in
            let trie = Trie(raw: raw, lexicon: self)
            var node: UInt32 = 0
            for byte in key.utf8 {
                guard let child = trie.child(of: node, letter: byte) else { return nil }
                node = child
            }
            let index = trie.wordIndex(node)
            return index == Self.noWord ? nil : trie.word(index)
        }
    }

    public func contains(_ key: String) -> Bool {
        word(forKey: key.lowercased()) != nil
    }

    /// Runs `body` with a view of the trie. The view is valid only inside `body`.
    func withTrie<R>(_ body: (Trie) throws -> R) rethrows -> R {
        try data.withUnsafeBytes { try body(Trie(raw: $0, lexicon: self)) }
    }
}

/// Unsafe, allocation-free accessors over the mapped bytes.
struct Trie {
    let raw: UnsafeRawBufferPointer
    let nodesOffset: Int
    let wordsOffset: Int
    let textOffset: Int

    init(raw: UnsafeRawBufferPointer, lexicon: Lexicon) {
        self.raw = raw
        nodesOffset = lexicon.nodesOffset
        wordsOffset = lexicon.wordsOffset
        textOffset = lexicon.textOffset
    }

    @inline(__always) private func u32(_ at: Int) -> UInt32 {
        UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: at, as: UInt32.self))
    }
    @inline(__always) private func u16(_ at: Int) -> UInt16 {
        UInt16(littleEndian: raw.loadUnaligned(fromByteOffset: at, as: UInt16.self))
    }

    @inline(__always) func firstChild(_ node: UInt32) -> UInt32 { u32(nodesOffset + Int(node) * Lexicon.nodeSize) }
    @inline(__always) func wordIndex(_ node: UInt32) -> UInt32 { u32(nodesOffset + Int(node) * Lexicon.nodeSize + 4) }
    @inline(__always) func childCount(_ node: UInt32) -> Int { Int(raw[nodesOffset + Int(node) * Lexicon.nodeSize + 8]) }
    @inline(__always) func letter(_ node: UInt32) -> UInt8 { raw[nodesOffset + Int(node) * Lexicon.nodeSize + 9] }

    func child(of node: UInt32, letter: UInt8) -> UInt32? {
        let first = firstChild(node)
        for i in 0..<UInt32(childCount(node)) where self.letter(first + i) == letter {
            return first + i
        }
        return nil
    }

    func zipf(_ index: UInt32) -> Double {
        Double(u16(wordsOffset + Int(index) * Lexicon.wordSize + 6)) / 100
    }

    func word(_ index: UInt32) -> Lexicon.Word {
        let base = wordsOffset + Int(index) * Lexicon.wordSize
        let offset = textOffset + Int(u32(base))
        let length = Int(u16(base + 4))
        let text = String(decoding: UnsafeRawBufferPointer(rebasing: raw[offset..<offset + length]), as: UTF8.self)
        return Lexicon.Word(text: text, zipf: zipf(index))
    }
}
