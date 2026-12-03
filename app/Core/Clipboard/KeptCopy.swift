import Foundation

public struct KeptCopy: Sendable, Equatable {
    public let items: [[String: Data]]
    public let count: Int

    public init(items: [[String: Data]], count: Int) {
        self.items = items
        self.count = count
    }
}
