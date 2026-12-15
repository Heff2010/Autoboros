import Foundation
import LatinIME

/// The word list: Android's English dictionary (LatinIME `main_en.dict`),
/// memory-mapped and read-only.
public final class Lexicon: @unchecked Sendable {
    public enum LoadError: Error {
        case missingResource
        case unreadable(URL)
    }

    /// Words the Android dictionary leaves out or spells differently, that
    /// should never be corrected. Lowercase. Keep this list short.
    public static let handKeptWords: Set<String> = ["lol", "ok", "wifi", "app"]

    let handle: OpaquePointer

    public static func bundled() throws -> Lexicon {
        guard let url = Bundle.module.url(forResource: "main_en", withExtension: "dict") else {
            throw LoadError.missingResource
        }
        return try Lexicon(contentsOf: url)
    }

    public init(contentsOf url: URL) throws {
        guard let handle = url.withUnsafeFileSystemRepresentation({ path in
            path.flatMap { lime_dictionary_open($0) }
        }) else {
            throw LoadError.unreadable(url)
        }
        self.handle = handle
    }

    deinit {
        lime_dictionary_close(handle)
    }

    /// The word's frequency in the dictionary, 0-255, or nil if it isn't a
    /// word. The spelling must match exactly, including capitals.
    public func probability(of word: String) -> Int? {
        let codes = word.unicodeScalars.map { Int32($0.value) }
        let result = codes.withUnsafeBufferPointer {
            lime_word_probability(handle, $0.baseAddress, Int32($0.count))
        }
        return result == Int32(LIME_NOT_A_PROBABILITY) ? nil : Int(result)
    }

    /// Whether the dictionary has this exact spelling.
    public func contains(_ word: String) -> Bool {
        probability(of: word) != nil
    }
}
