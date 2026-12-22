import Foundation

public struct SearchSource: Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let spot: Spot
    public let isOn: Bool
    public let hidden: [SearchRow]
    let aliases: [String: String]
    let hiddenRuns: Set<String>

    init(id: String, name: String, spot: Spot, isOn: Bool, hidden: [SearchRow] = [], aliases: [String: String] = [:]) {
        self.id = id
        self.name = name
        self.spot = spot
        self.isOn = isOn
        self.hidden = hidden
        self.aliases = aliases
        hiddenRuns = Set(hidden.map(\.item))
    }

    func runs(hiding row: SearchRow) -> Set<String> {
        row.source == id ? hiddenRuns.union([row.item]) : hiddenRuns
    }
}
