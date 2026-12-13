import Foundation

public struct ClipboardLoan: Sendable, Equatable {
    public let kept: [[String: Data]]
    public let count: Int

    public init(kept: [[String: Data]], count: Int) {
        self.kept = kept
        self.count = count
    }
}
