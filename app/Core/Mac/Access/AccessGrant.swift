import Foundation

public struct AccessGrant: Equatable, Sendable {
    public let spot: String?
    public let steps: [MacAccess]
    public private(set) var done: Set<MacAccess> = []
    public private(set) var reasons: [MacAccess: String] = [:]
    public private(set) var name: String?
    let opens: String?
    var inWindow = false

    public init(spot: String?, steps: [MacAccess], opens: String? = nil) {
        self.spot = spot
        self.steps = steps.filter { !$0.opensSettings } + steps.filter { $0.opensSettings && !$0.needsRestart } + steps.filter(\.needsRestart)
        self.opens = opens
    }

    init(_ spot: Spot, id: String, steps: [MacAccess], opens: String?) {
        self.init(spot: id, steps: steps, opens: opens)
        name = spot.name
        reasons = Dictionary(spot.needs.compactMap { need in need.reason.map { (need.access, $0) } }) { first, _ in first }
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

    public var question: String {
        step.map { reason(of: $0).trimmingCharacters(in: CharacterSet(charactersIn: ".")) } ?? "\(name ?? "Openspot") would like to \(MacAccess.wish(steps))"
    }

    public var message: String {
        let left = steps.filter { !done.contains($0) }
        guard let step = left.first else { return "" }
        let how = left.count == 1 && step.opensSettings
            ? "turn on Openspot in System Settings › \(step.place)"
            : "allow \(left.map(\.title).joined(separator: ", then "))"
        return "To do this, \(how)."
    }

    public var allow: String {
        step?.needsRestart == true ? "Quit & Reopen" : "Allow"
    }

    public func reason(of access: MacAccess) -> String {
        reasons[access] ?? access.purpose
    }

    var kept: [String] {
        [spot ?? ""] + steps.map(\.rawValue)
    }

    public mutating func take(_ statuses: [MacAccess: AccessStatus]) {
        done.formUnion(steps.filter { statuses[$0] == .allowed })
    }

    var text: String {
        let head: [(String, String?)] = [("item", "grant"), ("spot", spot), ("title", name ?? MacAccess.names(steps)), ("ask", question), ("message", step == nil ? nil : message), ("step", step?.rawValue), ("allow", step == nil ? nil : allow)]
        let blocks = [head] + steps.map { access -> [(String, String?)] in [
            ("item", access.rawValue), ("title", access.title), ("icon", access.symbol), ("color", String(format: "#%06x", access.tint)), ("state", done.contains(access) ? "done" : access == step ? "now" : "next"),
            ("place", access.place), ("how", access.switchLine), ("why", reason(of: access))
        ] }
        return blocks.map { fields in
            TextBlock(fields: fields.compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } }).text
        }.joined(separator: "\n")
    }
}
