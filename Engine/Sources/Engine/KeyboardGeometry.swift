import Foundation

/// A point on the keyboard. `x` is in key widths, `y` is in row heights,
/// both measured from the top-left of the top letter row.
public struct KeyPoint: Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    func distanceSquared(to other: KeyPoint) -> Double {
        let dx = x - other.x, dy = y - other.y
        return dx * dx + dy * dy
    }
}

/// One typed character and where the finger actually landed.
public struct Tap: Equatable, Sendable {
    public var character: Character
    /// The real touch point, or nil for characters without a letter key
    /// (such as an apostrophe from the symbols page).
    public var point: KeyPoint?

    public init(_ character: Character, at point: KeyPoint?) {
        self.character = character
        self.point = point
    }
}

/// The QWERTY letter layout. Rows start at 0, 0.5 and 1.5 key widths.
public enum KeyboardGeometry {
    static let rows: [(letters: String, start: Double)] = [
        ("qwertyuiop", 0), ("asdfghjkl", 0.5), ("zxcvbnm", 1.5),
    ]

    /// Key centers indexed by `letter - 'a'`.
    static let centers: [KeyPoint] = {
        var result = [KeyPoint](repeating: KeyPoint(x: 0, y: 0), count: 26)
        for (row, entry) in rows.enumerated() {
            for (i, letter) in entry.letters.utf8.enumerated() {
                result[Int(letter - UInt8(ascii: "a"))] = KeyPoint(x: entry.start + Double(i) + 0.5, y: Double(row) + 0.5)
            }
        }
        return result
    }()

    /// The center of a letter key, or nil if the character has no letter key.
    public static func center(of character: Character) -> KeyPoint? {
        guard let ascii = character.lowercased().first?.asciiValue,
              ascii >= UInt8(ascii: "a"), ascii <= UInt8(ascii: "z") else { return nil }
        return centers[Int(ascii - UInt8(ascii: "a"))]
    }

    /// The letter whose key center is closest to `point`.
    public static func nearestLetter(to point: KeyPoint) -> Character {
        var best = 0
        var bestDistance = Double.infinity
        for (i, center) in centers.enumerated() {
            let d = center.distanceSquared(to: point)
            if d < bestDistance { best = i; bestDistance = d }
        }
        return Character(UnicodeScalar(UInt8(ascii: "a") + UInt8(best)))
    }

    /// Taps at the exact key centers, for tests and for text without touch data.
    public static func taps(for word: String) -> [Tap] {
        word.map { Tap($0, at: center(of: $0)) }
    }
}
