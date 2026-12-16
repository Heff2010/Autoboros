import UIKit
import Engine

/// The keyboard extension. Turns key presses into text and runs corrections
/// off the main thread.
final class KeyboardViewController: UIInputViewController, KeyboardViewDelegate {
    private let keyboardView = KeyboardView()
    private var heightConstraint: NSLayoutConstraint?

    private var session: TypingSession?
    private var worker: CorrectionWorker?
    private var shift = ShiftState()

    /// The text before the cursor after our own last edit. If the host's text
    /// differs, the cursor moved or the text changed from outside.
    private var expectedContext: String?
    /// The last key was space, so another space may become ". ".
    private var lastKeyWasSpace = false

    override func viewDidLoad() {
        super.viewDidLoad()
        keyboardView.delegate = self
        keyboardView.translatesAutoresizingMaskIntoConstraints = false
        keyboardView.nextKeyboardButton.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        view.addSubview(keyboardView)
        let height = keyboardView.heightAnchor.constraint(equalToConstant: 216)
        height.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            keyboardView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboardView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyboardView.topAnchor.constraint(equalTo: view.topAnchor),
            keyboardView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            height,
        ])
        heightConstraint = height
        loadEngine()
    }

    private func loadEngine() {
        // The dictionary is memory-mapped, so loading it is quick.
        guard let lexicon = try? Lexicon.bundled() else { return }
        let autocorrector = Autocorrector(corrector: Corrector(lexicon: lexicon), rejections: FileRejectionStore(url: Self.rejectionsURL))
        session = TypingSession(autocorrector: autocorrector)
        worker = CorrectionWorker(autocorrector: autocorrector)
    }

    /// In the keyboard's own container. The keyboard can't write to the app's.
    private static var rejectionsURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("rejections.txt")
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        keyboardView.page = .letters
        session?.reset()
        lastKeyWasSpace = false
        refreshFromHost()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        stopSystemTouchDelay()
    }

    /// iOS holds back touches near the screen edges (the side swipes and the
    /// home indicator) while it checks for its own gestures. On a keyboard
    /// that makes the outer keys and the bottom row lag or drop quick taps.
    /// Let touches through at once; the gestures themselves still work.
    private func stopSystemTouchDelay() {
        var current: UIView? = view
        while let v = current {
            for recognizer in v.gestureRecognizers ?? [] {
                recognizer.delaysTouchesBegan = false
                recognizer.delaysTouchesEnded = false
            }
            current = v.superview
        }
    }

    override func viewWillLayoutSubviews() {
        keyboardView.showsNextKeyboard = needsInputModeSwitchKey
        super.viewWillLayoutSubviews()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if textDocumentProxy.documentContextBeforeInput != expectedContext {
            session?.reset()
            lastKeyWasSpace = false
        }
        refreshFromHost()
    }

    /// Return key title and automatic capitals, from the host's text field.
    private func refreshFromHost() {
        keyboardView.returnTitle = Self.returnTitle(for: textDocumentProxy.returnKeyType ?? .default)
        updateAutomaticShift()
        expectedContext = textDocumentProxy.documentContextBeforeInput
    }

    private func updateAutomaticShift() {
        let mode: AutoCapitalization
        switch textDocumentProxy.autocapitalizationType ?? .sentences {
        case .none: mode = .none
        case .words: mode = .words
        case .allCharacters: mode = .allCharacters
        default: mode = .sentences
        }
        shift.setAutomatic(TextRules.shouldCapitalize(before: textDocumentProxy.documentContextBeforeInput, mode: mode))
        keyboardView.shiftMode = shift.mode
    }

    private var correctionsAllowed: Bool {
        textDocumentProxy.autocorrectionType != .no
    }

    // MARK: Keys

    func keyboardView(_ view: KeyboardView, didPress key: Key, at point: KeyPoint?) {
        switch key.kind {
        case .character(let s):
            let text = shift.isUppercase ? s.uppercased() : s
            if keyboardView.page == .letters { shift.letterTyped() }
            for character in text { type(character, at: point) }
            lastKeyWasSpace = false
        case .space:
            if lastKeyWasSpace, TextRules.shouldInsertPeriod(before: textDocumentProxy.documentContextBeforeInput) {
                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(". ")
                session?.reset()
                lastKeyWasSpace = false
            } else {
                type(" ", at: nil)
                lastKeyWasSpace = true
            }
            if keyboardView.page != .letters { keyboardView.page = .letters }
        case .returnKey:
            type("\n", at: nil)
            lastKeyWasSpace = false
        case .shift:
            shift.tap(at: ProcessInfo.processInfo.systemUptime)
            keyboardView.shiftMode = shift.mode
            return
        case .page(let page):
            keyboardView.page = page
            return
        case .backspace, .nextKeyboard:
            return
        }
        afterEdit()
    }

    func keyboardViewDidPressBackspace(_ view: KeyboardView) {
        if let session {
            apply(session.backspace())
        } else {
            textDocumentProxy.deleteBackward()
        }
        lastKeyWasSpace = false
        afterEdit()
    }

    private func type(_ character: Character, at point: KeyPoint?) {
        guard let session else {
            textDocumentProxy.insertText(String(character))
            return
        }
        let (edits, pending) = session.typeDeferringCorrection(character, at: point)
        apply(edits)
        guard let pending, correctionsAllowed, let worker else { return }
        Task { [weak self] in
            let correction = await worker.correction(for: pending.taps)
            // Back on the main thread. If another key was pressed meanwhile,
            // resolve returns nothing and the stale result is dropped.
            guard let self, let session = self.session else { return }
            let edits = session.resolve(pending, with: correction)
            guard !edits.isEmpty else { return }
            self.apply(edits)
            self.afterEdit()
        }
    }

    private func apply(_ edits: [TextEdit]) {
        for edit in edits {
            switch edit {
            case .deleteBackward(let count):
                for _ in 0..<count { textDocumentProxy.deleteBackward() }
            case .insert(let text):
                textDocumentProxy.insertText(text)
            }
        }
    }

    private func afterEdit() {
        updateAutomaticShift()
        expectedContext = textDocumentProxy.documentContextBeforeInput
    }

    private static func returnTitle(for type: UIReturnKeyType) -> String {
        switch type {
        case .go: return "go"
        case .google, .yahoo, .search: return "search"
        case .join: return "join"
        case .next: return "next"
        case .route: return "route"
        case .send: return "send"
        case .done: return "done"
        case .emergencyCall: return "call"
        case .continue: return "continue"
        default: return "return"
        }
    }
}
