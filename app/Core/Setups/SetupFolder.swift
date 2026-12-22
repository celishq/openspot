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
        scan(inUse: config.read().setupName)
    }

    private func scan(inUse: String?) -> SetupScan {
        let files = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        return SetupScan(inUse: inUse, others: files.filter { $0.pathExtension == Self.fileExtension }.map { $0.deletingPathExtension().lastPathComponent })
    }

    public func read(_ name: String) throws -> Setup {
        let found = try find(name, in: scan())
        return found.isInUse ? config.read().setup : try part(of: found.name)
    }

    @discardableResult
    public func use(_ name: String, installed: [Spot] = [], core: [Spot] = [], allow: (SetupChange) throws -> Void = { _ in }) throws -> SetupChange {
        try exchange(installed: installed, core: core, allow: allow) { _, scan in
            let found = try find(name, in: scan)
            return found.isInUse ? nil : (found.name, try part(of: found.name), false)
        }
    }

    @discardableResult
    public func make(_ name: String, isEmpty: Bool = false, installed: [Spot] = [], core: [Spot] = [], allow: (SetupChange) throws -> Void = { _ in }) throws -> SetupChange {
        let new = try Self.checked(name)
        return try exchange(installed: installed, core: core, allow: allow) { now, scan in
            try refuse(new, in: scan)
            return (new, isEmpty ? Setup() : now, !isEmpty)
        }
    }

    func add(_ name: String, _ part: Setup) throws -> String {
        let base = try Self.checked(name)
        return try lock.hold {
            if config.read().setupName == nil { try config.change { $0.set(setupName: firstName(in: scan())) } }
            let scan = scan()
            let free = NameRule.free(base) { scan.find($0) != nil }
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
                try config.change { $0.set(setupName: new) }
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
            try endAlone()
            return found.name
        }
    }

    public func settle() throws {
        guard config.read().setupName != nil else { return }
        try lock.hold {
            try settleTokens()
            try endAlone()
        }
    }

    private func endAlone() throws {
        guard scan().items.map(\.isInUse) == [true] else { return }
        try config.change { $0.set(setupName: nil) }
        try secrets.endSetups()
    }

    private func firstName(in scan: SetupScan) -> String {
        NameRule.free(Self.firstName) { scan.find($0) != nil }
    }

    public func forget(where isGone: (String) -> Bool) throws {
        try lock.hold {
            let scan = scan()
            guard scan.items.contains(where: \.isInUse) else { return }
            for item in scan.items { try change(item) { $0.arrangement.forget(where: isGone) } }
        }
    }

    func clean(_ name: String, installed: Set<String>) throws -> [String] {
        try lock.hold {
            let found = try find(name, in: scan())
            let gone = try read(found.name).missing(from: installed)
            try change(found) { $0.forget(where: gone.contains) }
            return gone
        }
    }

    private func change(_ item: SetupScan.Item, _ work: (inout Setup) -> Void) throws {
        if item.isInUse {
            try config.change { work(&$0.setup) }
        } else {
            var part = try part(of: item.name)
            work(&part)
            try write(part, as: item.name)
        }
    }

    private func settleTokens() throws {
        try secrets.read()
        guard let setup = config.read().setupName else { return }
        try secrets.settle(in: setup) { FileManager.default.fileExists(atPath: file(of: $0).path) }
    }

    private func exchange(
        installed: [Spot], core: [Spot], allow: (SetupChange) throws -> Void, _ next: (Setup, SetupScan) throws -> (name: String, part: Setup, copiesSecrets: Bool)?
    ) throws -> SetupChange {
        try lock.hold {
            try settleTokens()
            var change = SetupChange(name: "", left: "", stopped: [], changed: [])
            var copies: Bool?
            var left = Self.firstName
            try config.change { now in
                left = now.setupName ?? firstName(in: scan(inUse: nil))
                now.arrangement.name(installed.map(\.id))
                guard var (name, part, copiesSecrets) = try next(now.setup, scan(inUse: now.setupName)) else {
                    change = SetupChange(name: left, left: left, stopped: [], changed: [])
                    return
                }
                guard left.caseInsensitiveCompare(name) != .orderedSame else {
                    throw SpotError.failed(1, "Openspot names what you have now \(left). Pick another name for the new setup.")
                }
                for spot in installed.map(\.id) where !part.arrangement.names(spot) {
                    part.arrangement.name([spot])
                    part.set(setting: ReservedSetting.enabled, of: spot, to: "false")
                }
                change = SetupChange(name: name, left: left, from: now.setup, to: part, secrets: copiesSecrets ? [] : secretChanges(to: name), spots: installed + core)
                try allow(change)
                try write(now.setup, as: left)
                now.take(part, named: name)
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

    private func part(of name: String) throws -> Setup {
        do {
            return Config(document: try ConfigDocument(text: try String(contentsOf: file(of: name), encoding: .utf8))).setup
        } catch {
            throw SpotError.failed(1, "The setup \(name) cannot be read, so Openspot changed nothing. \((error as? SpotError)?.reason ?? error.localizedDescription)")
        }
    }

    private func write(_ part: Setup, as name: String) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Config(part).text.write(to: file(of: name), atomically: true, encoding: .utf8)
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
        try NameRule(noun: "setup", example: "Work", barred: ["/", ":"]).check(name)
        return name
    }
}
