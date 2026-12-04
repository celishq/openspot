import Foundation

public struct AccessGrant: Equatable, Sendable {
    public let spot: String?
    public let steps: [MacAccess]
    public private(set) var done: Set<MacAccess> = []
    public private(set) var whys: [MacAccess: String] = [:]
    public private(set) var name: String?
    let opens: String?

    public init(spot: String?, steps: [MacAccess], opens: String? = nil) {
        self.spot = spot
        self.steps = steps.filter { !$0.needsRestart } + steps.filter(\.needsRestart)
        self.opens = opens
    }

    init(_ spot: Spot, id: String, steps: [MacAccess], opens: String?) {
        self.init(spot: id, steps: steps, opens: opens)
        name = spot.name
        whys = Dictionary(spot.needs.compactMap { need in need.why.map { (need.access, $0) } }) { first, _ in first }
    }

    init?(kept: [String], spot found: (String) -> Spot?) {
        guard let id = kept.first else { return nil }
        let steps = kept.dropFirst().compactMap(MacAccess.init(rawValue:))
        guard !steps.isEmpty else { return nil }
        if let spot = found(id) { self.init(spot, id: id, steps: steps, opens: nil) } else { self.init(spot: id.isEmpty ? nil : id, steps: steps) }
    }

    public var step: MacAccess? {
        steps.first { !done.contains($0) }
    }

    public func why(of access: MacAccess) -> String {
        whys[access] ?? access.purpose
    }

    var kept: [String] {
        [spot ?? ""] + steps.map(\.rawValue)
    }

    public mutating func take(_ statuses: [MacAccess: AccessStatus]) {
        done.formUnion(steps.filter { statuses[$0] == .allowed })
    }

    var block: TextBlock {
        let listed = { (steps: [MacAccess]) in steps.isEmpty ? nil : steps.map(\.rawValue).joined(separator: ",") }
        let fields: [(String, String?)] = [
            ("item", "grant"), ("spot", spot), ("title", name), ("steps", listed(steps)), ("step", step?.rawValue),
            ("done", listed(steps.filter(done.contains))), ("place", step?.place), ("why", step.map(why)), ("restart", step?.needsRestart == true ? "true" : nil)
        ]
        return TextBlock(fields: fields.compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } })
    }

    var text: String {
        ([block] + steps.map { access in
            TextBlock(fields: [
                .init(key: "item", value: access.rawValue), .init(key: "title", value: access.title),
                .init(key: "state", value: done.contains(access) ? "done" : access == step ? "now" : "next")
            ])
        }).map(\.text).joined(separator: "\n")
    }
}
