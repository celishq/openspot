import Foundation

public struct AliasChange: Equatable, Sendable {
    public let alias: Alias
    public let moved: Alias?
    public let replaced: Alias?
}
