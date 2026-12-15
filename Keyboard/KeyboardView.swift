import UIKit
import Engine

@MainActor
protocol KeyboardViewDelegate: AnyObject {
    /// A key was pressed. `point` is the real touch point in engine
    /// coordinates, for keys on the letter page.
    func keyboardView(_ view: KeyboardView, didPress key: Key, at point: KeyPoint?)
    /// Backspace went down, or is repeating while held.
    func keyboardViewDidPressBackspace(_ view: KeyboardView)
}

/// Draws the keys and turns touches into key presses.
///
/// Keys are plain subviews that do not take touches themselves; this view
/// finds the key under each touch, so the gaps between keys still count.
final class KeyboardView: UIView {
    weak var delegate: KeyboardViewDelegate?

    /// The globe key. The view controller wires it to the system's keyboard
    /// switcher.
    let nextKeyboardButton = UIButton(type: .custom)

    var page: KeyPage = .letters { didSet { if page != oldValue { rebuildKeys() } } }
    var showsNextKeyboard = true { didSet { if showsNextKeyboard != oldValue { rebuildKeys() } } }
    var shiftMode: ShiftState.Mode = .off { didSet { if shiftMode != oldValue { refreshKeys() } } }
    var returnTitle = "return" { didSet { if returnTitle != oldValue { refreshKeys() } } }

    static let topInset: CGFloat = 6
    static let bottomInset: CGFloat = 4
    static let keyGapX: CGFloat = 3
    static let keyGapY: CGFloat = 5

    private var keyViews: [KeyView] = []
    private var keyViewsByRow: [[KeyView]] = []

    private struct ActiveTouch {
        let key: Key
        let point: KeyPoint?
        var committed = false
    }
    private var activeTouches: [ObjectIdentifier: ActiveTouch] = [:]
    private var touchOrder: [ObjectIdentifier] = []
    private var backspaceTimer: Timer?
    private var backspaceTouch: ObjectIdentifier?

    /// On a real iPhone, touches on fully clear parts of a keyboard
    /// extension never arrive, so taps in the gaps between keys were lost.
    /// A nearly invisible fill makes the whole area count. The simulator
    /// doesn't show the problem.
    static let touchableBackground = UIColor(white: 0, alpha: 0.01)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = Self.touchableBackground
        nextKeyboardButton.accessibilityIdentifier = "key-next-keyboard"
        nextKeyboardButton.accessibilityLabel = "Next keyboard"
        rebuildKeys()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Layout

    private var unitWidth: CGFloat { bounds.width / KeyLayout.columns }
    private var rowHeight: CGFloat {
        (bounds.height - Self.topInset - Self.bottomInset) / CGFloat(KeyLayout.rows)
    }

    private func cellRect(for key: Key) -> CGRect {
        CGRect(x: key.x * unitWidth, y: Self.topInset + CGFloat(key.row) * rowHeight,
               width: key.width * unitWidth, height: rowHeight)
    }

    private func rebuildKeys() {
        keyViews.forEach { $0.removeFromSuperview() }
        nextKeyboardButton.removeFromSuperview()
        let keys = KeyLayout.keys(for: page, showsNextKeyboard: showsNextKeyboard)
        keyViews = keys.map { KeyView(key: $0) }
        keyViewsByRow = (0..<KeyLayout.rows).map { row in keyViews.filter { $0.key.row == row } }
        for keyView in keyViews {
            addSubview(keyView)
            if keyView.key.kind == .nextKeyboard {
                keyView.addSubview(nextKeyboardButton)
            }
        }
        refreshKeys()
        setNeedsLayout()
    }

    private func refreshKeys() {
        for keyView in keyViews {
            keyView.update(shiftMode: shiftMode, returnTitle: returnTitle)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        for keyView in keyViews {
            keyView.frame = cellRect(for: keyView.key).insetBy(dx: Self.keyGapX, dy: Self.keyGapY)
        }
        nextKeyboardButton.frame = nextKeyboardButton.superview?.bounds ?? .zero
    }

    // MARK: Touches

    /// Engine coordinates: x in key widths, y in row heights from the top of
    /// the first letter row.
    private func keyPoint(for location: CGPoint) -> KeyPoint {
        KeyPoint(x: Double(location.x / unitWidth), y: Double((location.y - Self.topInset) / rowHeight))
    }

    private func keyView(at location: CGPoint) -> KeyView? {
        let row = min(max(Int(floor((location.y - Self.topInset) / rowHeight)), 0), KeyLayout.rows - 1)
        let x = location.x / unitWidth
        let candidates = keyViewsByRow[row].filter { $0.key.kind != .nextKeyboard }
        if let hit = candidates.first(where: { x >= $0.key.x && x < $0.key.x + $0.key.width }) {
            return hit
        }
        // Outside every key, such as the ends of the middle row: nearest key.
        return candidates.min {
            abs($0.key.x + $0.key.width / 2 - x) < abs($1.key.x + $1.key.width / 2 - x)
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let location = touch.location(in: self)
            guard let keyView = keyView(at: location) else { continue }
            let key = keyView.key
            // A new touch while another is still down: type the earlier one
            // now, so fast typing keeps its order.
            commitPendingTouches()
            let id = ObjectIdentifier(touch)
            let point = page == .letters ? keyPoint(for: location) : nil
            var active = ActiveTouch(key: key, point: point)
            keyView.isHighlighted = true
            switch key.kind {
            case .backspace:
                active.committed = true
                delegate?.keyboardViewDidPressBackspace(self)
                startBackspaceRepeat(for: id)
            case .shift:
                active.committed = true
                delegate?.keyboardView(self, didPress: key, at: nil)
            default:
                break
            }
            activeTouches[id] = active
            touchOrder.append(id)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches, commit: true)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches, commit: false)
    }

    private func finish(_ touches: Set<UITouch>, commit: Bool) {
        for touch in touches {
            let id = ObjectIdentifier(touch)
            // iOS can cancel a tap near the screen edges for its own
            // gestures. Still type letters and spaces, which are easy to
            // undo, but not return or page keys.
            if commit || activeTouches[id].map({ Self.typesOnCancel($0.key) }) == true {
                commitTouch(id)
            }
            if let key = activeTouches[id]?.key {
                keyViews.first { $0.key == key }?.isHighlighted = false
            }
            activeTouches[id] = nil
            touchOrder.removeAll { $0 == id }
            if backspaceTouch == id { stopBackspaceRepeat() }
        }
    }

    private static func typesOnCancel(_ key: Key) -> Bool {
        switch key.kind {
        case .character, .space: return true
        default: return false
        }
    }

    private func commitPendingTouches() {
        for id in touchOrder { commitTouch(id) }
    }

    private func commitTouch(_ id: ObjectIdentifier) {
        guard var active = activeTouches[id], !active.committed else { return }
        active.committed = true
        activeTouches[id] = active
        delegate?.keyboardView(self, didPress: active.key, at: active.point)
    }

    private func startBackspaceRepeat(for id: ObjectIdentifier) {
        stopBackspaceRepeat()
        backspaceTouch = id
        backspaceTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.backspaceTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.delegate?.keyboardViewDidPressBackspace(self)
                    }
                }
            }
        }
    }

    private func stopBackspaceRepeat() {
        backspaceTimer?.invalidate()
        backspaceTimer = nil
        backspaceTouch = nil
    }
}

/// One key's drawing. Plain on purpose: the real look comes in Phase 4.
final class KeyView: UIView {
    let key: Key
    private let label = UILabel()
    private let icon = UIImageView()

    var isHighlighted = false { didSet { applyColors() } }
    private var isActive = false

    private static let characterColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.42, alpha: 1) : .white }
    private static let functionColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.26, alpha: 1) : UIColor(white: 0.70, alpha: 1) }
    private static let pressedColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.6, alpha: 1) : UIColor(white: 0.82, alpha: 1) }
    private static let textColor = UIColor { $0.userInterfaceStyle == .dark ? .white : .black }
    /// Shift when on: the key fills with the text color and the arrow turns
    /// the background color, so on and off can't be confused.
    private static let activeColor = textColor
    private static let activeTextColor = UIColor { $0.userInterfaceStyle == .dark ? .black : .white }

    init(key: Key) {
        self.key = key
        super.init(frame: .zero)
        isUserInteractionEnabled = key.kind == .nextKeyboard
        layer.cornerRadius = 5
        isAccessibilityElement = key.kind != .nextKeyboard
        accessibilityIdentifier = key.identifier
        accessibilityTraits = .keyboardKey

        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.5
        icon.contentMode = .center
        addSubview(label)
        addSubview(icon)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 2, dy: 0)
        icon.frame = bounds
    }

    func update(shiftMode: ShiftState.Mode, returnTitle: String) {
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        var text: String?
        var symbol: String?
        isActive = false
        switch key.kind {
        case .character(let s):
            text = shiftMode == .off ? s : s.uppercased()
            label.font = .systemFont(ofSize: 24)
            accessibilityLabel = text
        case .shift:
            switch shiftMode {
            case .off: symbol = "shift"; accessibilityValue = "off"
            case .on: symbol = "shift.fill"; accessibilityValue = "on"
            case .locked: symbol = "capslock.fill"; accessibilityValue = "caps lock"
            }
            isActive = shiftMode != .off
            accessibilityLabel = "shift"
        case .backspace:
            symbol = "delete.left"
            accessibilityLabel = "delete"
        case .page(.letters):
            text = "ABC"
        case .page(.numbers):
            text = "123"
        case .page(.symbols):
            text = "#+="
        case .nextKeyboard:
            symbol = "globe"
        case .space:
            text = "space"
        case .returnKey:
            text = returnTitle
        }
        if case .character = key.kind {} else {
            label.font = .systemFont(ofSize: 16)
            if let text { accessibilityLabel = text }
        }
        label.text = text
        icon.image = symbol.flatMap { UIImage(systemName: $0, withConfiguration: symbolConfig) }
        applyColors()
    }

    private var isFunctionKey: Bool {
        switch key.kind {
        case .character, .space: return false
        default: return true
        }
    }

    private func applyColors() {
        if isActive {
            backgroundColor = Self.activeColor
            icon.tintColor = Self.activeTextColor
        } else {
            backgroundColor = isHighlighted ? Self.pressedColor : (isFunctionKey ? Self.functionColor : Self.characterColor)
            icon.tintColor = Self.textColor
        }
        label.textColor = Self.textColor
    }
}
