import Foundation
import Security
import Synchronization

public final class SecretStore: Equatable, Sendable {
    public typealias Values = [String: [String: String]]

    static let shortest = 8
    private static let service = "dev.openspot.secrets"
    private static let account = "values"
    private static let fileName = "secrets.json"
    let file: URL?
    private let kept = Mutex<Values?>(nil)

    init(file: URL?) {
        self.file = file
    }

    public static func == (left: SecretStore, right: SecretStore) -> Bool {
        left === right
    }

    public static func standard(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        devState: String? = Bundle.main.object(forInfoDictionaryKey: "OpenspotDevState") as? String
    ) -> SecretStore {
        standard(own: SpotsFolder.ownConfig(environment: environment, devState: devState))
    }

    static func standard(own: URL?) -> SecretStore {
        SecretStore(file: own?.appendingPathComponent(fileName))
    }

    @discardableResult
    public func read() throws -> Values {
        try kept.withLock { values in
            if let values { return values }
            let read = try load()
            values = read
            return read
        }
    }

    func values(of spot: String) -> [String: String] {
        kept.withLock { $0?[spot] ?? [:] }
    }

    func keep(_ value: String?, key: String, of spot: String) throws {
        _ = try change { $0[spot, default: [:]][key] = value }
    }

    func remove(where isGone: (String) -> Bool) throws {
        try change { all in
            for place in all.keys where place != Self.setupPlace && isGone(Self.spot(in: place)) { all[place] = nil }
        }
    }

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
        kept.withLock { $0?[Self.prefix(of: setup) + spot] ?? [:] }
    }

    func spotsInUse() -> Set<String> {
        kept.withLock { Set(($0 ?? [:]).keys.filter { !$0.hasPrefix(Self.setupPlace) }) }
    }

    func spots(in setup: String) -> Set<String> {
        kept.withLock { Set(($0 ?? [:]).keys.filter { $0.hasPrefix(Self.prefix(of: setup)) }.map(Self.spot(in:))) }
    }

    static let setupPlace = "setup:"
    private static let inUseKey = "in-use"

    private static func prefix(of setup: String) -> String {
        "\(setupPlace)\(setup)/"
    }

    private static func spot(in place: String) -> String {
        guard place.hasPrefix(setupPlace), let slash = place.firstIndex(of: "/") else { return place }
        return String(place[place.index(after: slash)...])
    }

    func forget() throws {
        try kept.withLock { values in
            if let file {
                if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
            } else {
                try write([:])
            }
            values = [:]
        }
    }

    private func change<Result: Sendable>(_ work: (inout Values) -> Result) throws -> Result {
        try kept.withLock { values in
            var all = try values ?? load()
            let result = work(&all)
            all = all.filter { !$0.value.isEmpty }
            try write(all)
            values = all
            return result
        }
    }

    private func load() throws -> Values {
        let data: Data?
        if let file {
            data = FileManager.default.fileExists(atPath: file.path) ? try Data(contentsOf: file) : nil
        } else {
            data = try item()
        }
        guard let data else { return [:] }
        return try JSONDecoder().decode(Values.self, from: data)
    }

    private func write(_ all: Values) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(all)
        if let file {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
            return try data.write(to: file)
        }
        guard !all.isEmpty else {
            let status = SecItemDelete(query() as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw Self.fault(status) }
            return
        }
        let status = SecItemUpdate(query() as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            let added = SecItemAdd(query(adding: [kSecValueData: data, kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock]) as CFDictionary, nil)
            guard added == errSecSuccess else { throw Self.fault(added) }
            return
        }
        guard status == errSecSuccess else { throw Self.fault(status) }
    }

    private func item() throws -> Data? {
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query(adding: [kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) as CFDictionary, &result)
        guard status != errSecItemNotFound else { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw Self.fault(status) }
        return data
    }

    private func query(adding more: [CFString: Any] = [:]) -> [CFString: Any] {
        var query: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service, kSecAttrAccount: Self.account]
        if AccountStore.keychain == .synced { query[kSecUseDataProtectionKeychain] = true }
        return query.merging(more) { _, new in new }
    }

    private static func fault(_ status: OSStatus) -> SpotError {
        .fault("Openspot cannot reach the secrets of your spots in the Keychain. \(SecCopyErrorMessageString(status, nil) as String? ?? "Error \(status).")")
    }
}
