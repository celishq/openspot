import Foundation

public struct UseReasons: Equatable, Sendable {
    public private(set) var names: [String] = []
    public private(set) var reasons: [String: String] = [:]

    public var isEmpty: Bool {
        names.isEmpty
    }

    public func contains(_ use: SpotUse) -> Bool {
        names.contains(use.rawValue)
    }

    func uses(of spot: String) throws -> Set<SpotUse> {
        try SpotUse.set(names, of: spot)
    }

    mutating func take(_ use: String, _ value: ConfigDocument.Value?, fault: @autoclosure () -> SpotError) throws {
        guard case .string(let reason)? = value else { throw fault() }
        let use = SpotUse(word: use)?.rawValue ?? use
        names.append(use)
        if !reason.isEmpty { reasons[use] = reason }
    }

    mutating func list(_ use: SpotUse) {
        if !contains(use) { names.append(use.rawValue) }
    }

    mutating func add(_ other: UseReasons) {
        names += other.names
        reasons.merge(other.reasons) { own, _ in own }
    }
}
