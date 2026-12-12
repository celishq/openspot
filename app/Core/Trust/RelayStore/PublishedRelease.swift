import Foundation

public struct PublishedRelease: Equatable, Sendable {
    public let version: Int
    public let standing: ReleaseStanding

    public init(version: Int, standing: ReleaseStanding) {
        self.version = version
        self.standing = standing
    }
}
