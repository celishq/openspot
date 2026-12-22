import Foundation

public struct SetupFolder: Sendable {
    static let folderName = "setups"
    static let firstName = "Main"
    private static let fileExtension = "toml"

    public let url: URL
    public let config: ConfigFile
    let secrets: SecretStore

    public init(config: ConfigFile, secrets: SecretStore) {
        url = config.url.deletingLastPathComponent().appendingPathComponent(Self.folderName, isDirectory: true)
        self.config = config
        self.secrets = secrets
    }

    public init(places: AppPlaces) {
        self.init(config: places.config, secrets: places.secrets)
    }

    public func scan() -> SetupScan {
        scan(inUse: config.read().setup)
    }

    private func scan(inUse: String?) -> SetupScan {
        let files = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return SetupScan(inUse: inUse, others: files.filter { $0.pathExtension == Self.fileExtension }.map { $0.deletingPathExtension().lastPathComponent })
    }

    public func read(_ name: String) throws -> Config {
        let found = try find(name, in: scan())
        return found.isInUse ? config.read().setupPart : try part(of: found.name)
    }

    @discardableResult
    public func use(_ name: String, installed: [String] = [], allow: (SetupChange) throws -> Void = { _ in }) throws -> SetupChange {
        try exchange(installed: installed, allow: allow) { _, scan in
            let found = try find(name, in: scan)
            return found.isInUse ? nil : (found.name, try part(of: found.name), false)
        }
    }

    @discardableResult
    public func make(_ name: String, isEmpty: Bool = false, installed: [String] = [], allow: (SetupChange) throws -> Void = { _ in }) throws -> SetupChange {
        let new = try Self.checked(name)
        return try exchange(installed: installed, allow: allow) { now, scan in
            try refuse(new, in: scan)
            return (new, isEmpty ? Config() : now.setupPart, !isEmpty)
        }
    }

    func add(_ name: String, _ part: Config) throws -> String {
        let base = try Self.checked(name)
        return try lock.hold {
            if config.read().setup == nil { try config.change { $0.set(setup: Self.firstName) } }
            let scan = scan()
            var free = base
            var number = 2
            while scan.find(free) != nil {
                free = "\(base) \(number)"
                number += 1
            }
            try write(part, as: free)
            return free
        }
    }

    @discardableResult
    public func rename(_ old: String, to name: String) throws -> String {
        let new = try Self.checked(name)
        return try lock.hold {
            let scan = scan()
            let found = try find(old, in: scan)
            if found.name.caseInsensitiveCompare(new) != .orderedSame { try refuse(new, in: scan) }
            if found.isInUse {
                try config.change { $0.set(setup: new) }
            } else {
                try FileManager.default.moveItem(at: file(of: found.name), to: file(of: new))
            }
            try secrets.rename(setup: found.name, to: new)
            return new
        }
    }

    @discardableResult
    public func delete(_ name: String, trash: (URL) throws -> Void = AppPlaces.systemTrash) throws -> String {
        try lock.hold {
            let found = try find(name, in: scan())
            guard !found.isInUse else {
                throw SpotError.failed(1, "The setup \(found.name) is in use, so it cannot be deleted. Switch to another with `openspot setup use <name>` first.")
            }
            try trash(file(of: found.name))
            try secrets.remove(setup: found.name)
            return found.name
        }
    }

    public func settle() throws {
        guard config.read().setup != nil else { return }
        try lock.hold { try settleTokens() }
    }

    public func forget(where isGone: (String) -> Bool) throws {
        try lock.hold {
            let scan = scan()
            guard scan.items.contains(where: \.isInUse) else { return }
            try config.change { $0.arrangement.forget(where: isGone) }
            for item in scan.items where !item.isInUse {
                var part = try part(of: item.name)
                part.arrangement.forget(where: isGone)
                try write(part, as: item.name)
            }
        }
    }

    func clean(_ name: String, installed: Set<String>) throws -> [String] {
        try lock.hold {
            let found = try find(name, in: scan())
            let gone = try read(found.name).missing(from: installed)
            if found.isInUse {
                try config.change { $0.forget(where: gone.contains) }
            } else {
                var part = try part(of: found.name)
                part.forget(where: gone.contains)
                try write(part, as: found.name)
            }
            return gone
        }
    }

    private func settleTokens() throws {
        try secrets.read()
        guard let setup = config.read().setup else { return }
        try secrets.settle(in: setup) { FileManager.default.fileExists(atPath: file(of: $0).path) }
    }

    private func exchange(
        installed: [String], allow: (SetupChange) throws -> Void, _ next: (Config, SetupScan) throws -> (name: String, part: Config, copiesSecrets: Bool)?
    ) throws -> SetupChange {
        try lock.hold {
            try settleTokens()
            var change = SetupChange(name: "", left: "", stopped: [], changed: [])
            var copies: Bool?
            var left = Self.firstName
            try config.change { now in
                left = now.setup ?? Self.firstName
                now.arrangement.name(installed)
                guard var (name, part, copiesSecrets) = try next(now, scan(inUse: now.setup)) else {
                    change = SetupChange(name: left, left: left, stopped: [], changed: [])
                    return
                }
                guard left.caseInsensitiveCompare(name) != .orderedSame else {
                    throw SpotError.failed(1, "Openspot names what you have now \(left). Pick another name for the new setup.")
                }
                for spot in installed where !part.arrangement.names(spot) {
                    part.arrangement.name([spot])
                    part.set(setting: ReservedSetting.enabled, of: spot, to: "false")
                }
                change = SetupChange(name: name, left: left, from: now, to: part, secrets: copiesSecrets ? [] : secretChanges(to: name))
                try allow(change)
                try write(now.setupPart, as: left)
                now.takeSetup(of: part)
                now.set(setup: name)
                copies = copiesSecrets
            }
            if let copies { try secrets.swap(from: left, to: change.name, copies: copies) }
            let stale = file(of: change.name)
            if FileManager.default.fileExists(atPath: stale.path) { try FileManager.default.removeItem(at: stale) }
            return change
        }
    }

    private func secretChanges(to name: String) -> Set<String> {
        secrets.spotsInUse().union(secrets.spots(in: name)).filter { secrets.values(of: $0) != secrets.values(of: $0, in: name) }
    }

    private var lock: FileLock {
        FileLock(beside: url)
    }

    private func file(of name: String) -> URL {
        url.appendingPathComponent(name).appendingPathExtension(Self.fileExtension)
    }

    private func part(of name: String) throws -> Config {
        do {
            return Config(document: try ConfigDocument(text: try String(contentsOf: file(of: name), encoding: .utf8))).setupPart
        } catch {
            throw SpotError.failed(1, "The setup \(name) cannot be read, so Openspot changed nothing. \((error as? SpotError)?.reason ?? error.localizedDescription)")
        }
    }

    private func write(_ part: Config, as name: String) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try part.text.write(to: file(of: name), atomically: true, encoding: .utf8)
    }

    private func find(_ name: String, in scan: SetupScan) throws -> SetupScan.Item {
        guard let found = scan.find(name) else {
            throw SpotError.failed(1, "There is no setup named \(name). Run `openspot setup list` to see each one.")
        }
        return found
    }

    private func refuse(_ name: String, in scan: SetupScan) throws {
        if let taken = scan.find(name) { throw SpotError.failed(1, "A setup named \(taken.name) is already there. Pick another name.") }
    }

    static func checked(_ given: String) throws -> String {
        let name = given.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { throw SpotError.failed(1, "A setup needs a name, such as `Work`.") }
        guard !name.contains("/"), !name.contains(":") else { throw SpotError.failed(1, "A setup's name cannot hold `/` or `:`. Pick a name such as `Work`.") }
        guard !name.hasPrefix(".") else { throw SpotError.failed(1, "A setup's name cannot start with `.`. Pick a name such as `Work`.") }
        guard name.rangeOfCharacter(from: .newlines) == nil else { throw SpotError.failed(1, "A setup's name cannot hold a new line. Pick a name such as `Work`.") }
        return name
    }
}
