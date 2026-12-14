import Foundation

public struct AccessGrant: Equatable, Sendable {
    public let spot: String?
    public let steps: [MacAccess]
    public private(set) var done: Set<MacAccess> = []
    public private(set) var reasons: [MacAccess: String] = [:]
    public private(set) var name: String?
    public private(set) var asked: Set<MacAccess> = []
    public private(set) var restarted: Set<MacAccess> = []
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
        restarted = Set(kept.compactMap { $0.hasPrefix(Self.restartMark) ? MacAccess(rawValue: String($0.dropFirst(Self.restartMark.count))) : nil })
    }

    private static let restartMark = "restarted="

    public var step: MacAccess? {
        steps.first { !done.contains($0) }
    }

    public var ask: String {
        step.map { reason(of: $0).trimmingCharacters(in: CharacterSet(charactersIn: ".")) } ?? name ?? MacAccess.names(steps)
    }

    public var message: String {
        let left = steps.filter { !done.contains($0) }
        guard let step = left.first else { return "" }
        if restarted.contains(step) { return "If Openspot is already on in System Settings › \(step.place), remove it with −, then turn it on again." }
        let how = left.count == 1 && step.opensSettings
            ? "turn on Openspot in System Settings › \(step.place)"
            : "allow \(left.map(\.title).joined(separator: ", then "))"
        return "To do this, \(how)."
    }

    public var allow: String {
        guard let step, step.opensSettings else { return "Allow" }
        return step.needsRestart && asked.contains(step) ? "Quit & Reopen" : "Open System Settings"
    }

    public func reason(of access: MacAccess) -> String {
        reasons[access] ?? access.purpose
    }

    var kept: [String] {
        [spot ?? ""] + steps.map(\.rawValue) + restarted.map { Self.restartMark + $0.rawValue }.sorted()
    }

    mutating func remember(asked: Set<MacAccess>, restarted: Set<MacAccess>) {
        self.asked = asked
        self.restarted = restarted
    }

    public mutating func take(_ statuses: [MacAccess: AccessStatus]) {
        done.formUnion(steps.filter { statuses[$0] == .allowed })
    }

    var text: String {
        let fields: [(String, String?)] = [("item", "grant"), ("spot", spot), ("title", name ?? MacAccess.names(steps)), ("ask", ask), ("message", step == nil ? nil : message), ("step", step?.rawValue), ("allow", step == nil ? nil : allow)]
        return TextBlock(fields: fields.compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } }).text
    }
}
