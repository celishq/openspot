import Foundation

@MainActor
final class Reply {
    private static let frameLimit = 4096

    let isFirst: Bool
    private var frames: [String] = []
    private var waiting: CheckedContinuation<String, Error>?

    init(isFirst: Bool, _ waiting: CheckedContinuation<String, Error>) {
        self.isFirst = isFirst
        self.waiting = waiting
    }

    nonisolated deinit {}

    var isWaiting: Bool {
        waiting != nil
    }

    func take(_ frame: String) {
        guard waiting != nil, frames.count < Self.frameLimit else { return }
        frames.append(frame)
        if isFirst { end(.ended) }
    }

    func end(_ end: ScriptCall.End) {
        guard let waiting else { return }
        self.waiting = nil
        if case .failed(let error) = end {
            waiting.resume(throwing: error)
        } else {
            waiting.resume(returning: frames.joined(separator: "\n"))
        }
    }
}
