import Foundation

public struct SignedRelease: Equatable, Sendable {
    public let author: Author
    public let version: Int
    public let line: String
    public let note: String?
    public let isFork: Bool
    public let isOwner: Bool
}
