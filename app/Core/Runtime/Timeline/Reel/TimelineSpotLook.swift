import Foundation

public struct TimelineSpotLook: Equatable, Sendable {
    public let id: String
    public let name: String
    public let symbol: String?

    init(id: String, spot: Spot?) {
        self.id = id
        self.symbol = spot?.symbol
        self.name = spot?.name ?? id.split(separator: "/").last.map { $0.split(separator: "-").map(\.capitalized).joined(separator: " ") } ?? id
    }
}
