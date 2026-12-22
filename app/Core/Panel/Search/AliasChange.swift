import Foundation

public struct AliasChange: Equatable, Sendable {
    public let alias: SearchAlias
    public let moved: SearchAlias?
    public let replaced: SearchAlias?
}
