import Foundation

public struct SearchRow: Hashable, Identifiable, Sendable {
    public let spot: String
    public let run: String?
    public let title: String

    static let names = "openspot/spots"

    init(spot: String, run: String? = nil, title: String) {
        self.spot = spot
        self.run = run
        self.title = title
    }

    init(source: String, item: String, title: String) {
        self.init(spot: source == Self.names ? item : source, run: source == Self.names ? nil : item, title: title)
    }

    public var id: String {
        run.map { "\(spot)\n\($0)" } ?? spot
    }

    var source: String {
        run == nil ? Self.names : spot
    }

    var item: String {
        run ?? spot
    }

    func titled(_ title: String) -> SearchRow {
        SearchRow(spot: spot, run: run, title: title)
    }
}
