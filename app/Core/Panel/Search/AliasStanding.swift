import Foundation

public struct AliasStanding: Equatable, Sendable {
    public let alias: SearchAlias
    public let name: String
    public let icon: String?
    public let isFound: Bool
}
