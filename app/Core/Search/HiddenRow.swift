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

    static let tableName = "search-hidden"

    var table: ConfigDocument.Table {
        ConfigDocument.Table(Self.tableName, [("spot", .string(spot)), ("run", .string(run)), ("title", .string(title))])
    }

    func names(_ other: HiddenRow) -> Bool {
        spot == other.spot && run == other.run
    }
}
