import CoreGraphics

/// Which set of keys is showing.
enum KeyPage: Equatable {
    case letters, numbers, symbols
}

enum KeyKind: Equatable {
    /// Inserts text. Letters follow shift.
    case character(String)
    case shift
    case backspace
    case page(KeyPage)
    case nextKeyboard
    case space
    case returnKey
}

/// One key, placed on a grid that is 10 letter-key widths across and 4 rows
/// down. The letter rows match the engine's coordinates: the middle row
/// starts half a key in and the bottom letters start 1.5 keys in.
struct Key: Equatable {
    let kind: KeyKind
    let row: Int
    let x: CGFloat
    let width: CGFloat

    /// Stable name for UI tests, e.g. "key-a", "key-shift".
    var identifier: String {
        switch kind {
        case .character(let s): return "key-\(s)"
        case .shift: return "key-shift"
        case .backspace: return "key-backspace"
        case .page(.letters): return "key-letters"
        case .page(.numbers): return "key-numbers"
        case .page(.symbols): return "key-symbols"
        case .nextKeyboard: return "key-next-keyboard"
        case .space: return "key-space"
        case .returnKey: return "key-return"
        }
    }
}

enum KeyLayout {
    static let columns: CGFloat = 10
    static let rows = 4

    static func keys(for page: KeyPage, showsNextKeyboard: Bool) -> [Key] {
        var keys: [Key] = []

        func characterRow(_ row: Int, _ characters: [String], start: CGFloat, width: CGFloat = 1) {
            for (i, c) in characters.enumerated() {
                keys.append(Key(kind: .character(c), row: row, x: start + CGFloat(i) * width, width: width))
            }
        }
        func letters(_ s: String) -> [String] { s.map { String($0) } }

        switch page {
        case .letters:
            characterRow(0, letters("qwertyuiop"), start: 0)
            characterRow(1, letters("asdfghjkl"), start: 0.5)
            keys.append(Key(kind: .shift, row: 2, x: 0, width: 1.5))
            characterRow(2, letters("zxcvbnm"), start: 1.5)
        case .numbers:
            characterRow(0, letters("1234567890"), start: 0)
            characterRow(1, ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""], start: 0)
            keys.append(Key(kind: .page(.symbols), row: 2, x: 0, width: 1.5))
            characterRow(2, [".", ",", "?", "!", "'"], start: 1.5, width: 1.4)
        case .symbols:
            characterRow(0, ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="], start: 0)
            characterRow(1, ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"], start: 0)
            keys.append(Key(kind: .page(.numbers), row: 2, x: 0, width: 1.5))
            characterRow(2, [".", ",", "?", "!", "'"], start: 1.5, width: 1.4)
        }
        keys.append(Key(kind: .backspace, row: 2, x: 8.5, width: 1.5))

        let pageKey: KeyKind = page == .letters ? .page(.numbers) : .page(.letters)
        if showsNextKeyboard {
            keys.append(Key(kind: pageKey, row: 3, x: 0, width: 1.25))
            keys.append(Key(kind: .nextKeyboard, row: 3, x: 1.25, width: 1.25))
        } else {
            keys.append(Key(kind: pageKey, row: 3, x: 0, width: 2.5))
        }
        keys.append(Key(kind: .space, row: 3, x: 2.5, width: 5))
        keys.append(Key(kind: .returnKey, row: 3, x: 7.5, width: 2.5))
        return keys
    }
}
