import Foundation

public struct SignedRun: Equatable, Sendable {
    public let author: Author
    public let versions: [Int]
    public let line: String
    public let origin: String?
    public let isOwner: Bool
}
