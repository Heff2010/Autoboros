import Foundation

/// Runs the correction search on its own serial queue, so the keyboard can
/// return from every touch straight away.
///
/// The autocorrector's settings must not change after it is handed over, and
/// its rejection store must be safe to use from two threads (the keyboard
/// adds rejections on the main thread while searches read them here).
public final class CorrectionWorker: @unchecked Sendable {
    private let queue = DispatchQueue(label: "autoboros.correction", qos: .userInitiated)
    private let autocorrector: Autocorrector

    public init(autocorrector: Autocorrector) {
        self.autocorrector = autocorrector
    }

    public func correction(for taps: [Tap]) async -> Correction? {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.autocorrector.correction(for: taps))
            }
        }
    }
}
