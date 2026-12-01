import Foundation

public struct PlaygroundPlace: Hashable, Sendable {
    public enum Kind: String, Sendable {
        case block, example, mine
    }

    public let kind: Kind
    public let name: String

    public init(_ kind: Kind, _ name: String) {
        self.kind = kind
        self.name = name
    }

    public init?(place: String) {
        let parts = place.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2, let kind = Kind(rawValue: parts[0]) else { return nil }
        self.init(kind, parts[1])
    }

    public var place: String {
        "\(kind.rawValue)/\(name)"
    }
}
