import Foundation

public struct AliasStanding: Equatable, Sendable {
    public let alias: Alias
    public let name: String
    public let icon: String?
    public let isFound: Bool
}
