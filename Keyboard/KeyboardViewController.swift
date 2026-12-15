import UIKit
import Engine

/// Empty keyboard for Phase 0. Keys arrive in Phase 2.
final class KeyboardViewController: UIInputViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        _ = EngineInfo.version
    }
}
