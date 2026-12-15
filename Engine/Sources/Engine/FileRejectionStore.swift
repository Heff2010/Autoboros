import Foundation

/// Rejected corrections saved as one word per line. The keyboard keeps this
/// file in its own container, because it cannot write to the app's.
///
/// Safe to use from several threads.
public final class FileRejectionStore: RejectionStore, @unchecked Sendable {
    private let url: URL
    private let lock = NSLock()
    private var rejected: Set<String>

    public init(url: URL) {
        self.url = url
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        rejected = Set(text.split(separator: "\n").map(String.init))
    }

    public func isRejected(_ typedKey: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return rejected.contains(typedKey)
    }

    public func addRejection(_ typedKey: String) {
        lock.lock()
        defer { lock.unlock() }
        guard rejected.insert(typedKey).inserted else { return }
        let text = rejected.sorted().joined(separator: "\n") + "\n"
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: url, options: .atomic)
    }
}
