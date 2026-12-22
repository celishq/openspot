import Foundation

extension SecretStore {
    func swap(from left: String, to next: String, copies: Bool = false) throws {
        try change { all in
            let live = all.filter { !$0.key.hasPrefix(Self.setupPlace) }
            let kept = all.filter { $0.key.hasPrefix(Self.prefix(of: next)) }
            for spot in live.keys { all[Self.prefix(of: left) + spot] = live[spot] }
            if !copies {
                for spot in live.keys { all[spot] = nil }
                for (place, values) in kept { all[Self.spot(in: place)] = values }
            }
            for place in kept.keys { all[place] = nil }
            all[Self.setupPlace] = [Self.inUseKey: next]
        }
    }

    func settle(in setup: String, isThere: (String) -> Bool) throws {
        let settled = try read()[Self.setupPlace]?[Self.inUseKey]
        guard settled != setup else { return }
        if let settled { return try isThere(settled) ? swap(from: settled, to: setup) : rename(setup: settled, to: setup) }
        try change { $0[Self.setupPlace] = [Self.inUseKey: setup] }
    }

    func rename(setup old: String, to new: String) throws {
        try change { all in
            for (place, values) in all where place.hasPrefix(Self.prefix(of: old)) {
                all[place] = nil
                all[Self.prefix(of: new) + Self.spot(in: place)] = values
            }
            if all[Self.setupPlace]?[Self.inUseKey] == old { all[Self.setupPlace] = [Self.inUseKey: new] }
        }
    }

    func remove(setup: String) throws {
        try change { all in
            for place in all.keys where place.hasPrefix(Self.prefix(of: setup)) { all[place] = nil }
        }
    }

    func endSetups() throws {
        guard try read()[Self.setupPlace] != nil else { return }
        try change { $0[Self.setupPlace] = nil }
    }

    func values(of spot: String, in setup: String) -> [String: String] {
        known[Self.prefix(of: setup) + spot] ?? [:]
    }

    func spotsInUse() -> Set<String> {
        Set(known.keys.filter { !$0.hasPrefix(Self.setupPlace) })
    }

    func spots(in setup: String) -> Set<String> {
        Set(known.keys.filter { $0.hasPrefix(Self.prefix(of: setup)) }.map(Self.spot(in:)))
    }

    static let setupPlace = "setup:"
    private static let inUseKey = "in-use"

    private static func prefix(of setup: String) -> String {
        "\(setupPlace)\(setup)/"
    }

    static func spot(in place: String) -> String {
        guard place.hasPrefix(setupPlace), let slash = place.firstIndex(of: "/") else { return place }
        return String(place[place.index(after: slash)...])
    }
}
