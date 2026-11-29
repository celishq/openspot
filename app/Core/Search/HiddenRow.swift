import Foundation

public struct HiddenRow: Hashable, Identifiable, Sendable {
    public let spot: String
    public let run: String
    public let title: String

    public init(spot: String, run: String, title: String) {
        self.spot = spot
        self.run = run
        self.title = title
    }

    public var id: String {
        spot + "\n" + run
    }

    public static func == (left: HiddenRow, right: HiddenRow) -> Bool {
        left.spot == right.spot && left.run == right.run
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(spot)
        hasher.combine(run)
    }
}
