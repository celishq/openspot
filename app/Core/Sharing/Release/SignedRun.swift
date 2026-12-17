import Foundation

public struct SignedRun: Equatable, Sendable {
    public let author: Author
    public let line: String
    public let isOwner: Bool
}
