import Foundation

public struct SetupFolder: Sendable {
    static let folderName = "setups"
    static let firstName = "Main"
    private static let fileExtension = "toml"

    public let url: URL
    public let config: ConfigFile

    public init(config: ConfigFile) {
        url = config.url.deletingLastPathComponent().appendingPathComponent(Self.folderName, isDirectory: true)
        self.config = config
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
    public func use(_ name: String) throws -> String {
        try exchange { _, scan in
            let found = try find(name, in: scan)
            return found.isInUse ? nil : (found.name, try part(of: found.name))
        }
    }

    @discardableResult
    public func make(_ name: String, isEmpty: Bool = false, naming spots: [String] = []) throws -> String {
        let new = name.trimmingCharacters(in: .whitespaces)
        try check(new)
        return try exchange(naming: spots) { now, scan in
            try refuse(new, in: scan)
            return (new, isEmpty ? Config() : now.setupPart)
        }
    }

    @discardableResult
    public func rename(_ old: String, to name: String) throws -> String {
        let new = name.trimmingCharacters(in: .whitespaces)
        try check(new)
        return try lock.hold {
            let scan = scan()
            let found = try find(old, in: scan)
            if found.name.caseInsensitiveCompare(new) != .orderedSame { try refuse(new, in: scan) }
            if found.isInUse {
                try config.change { $0.set(setup: new) }
            } else {
                try FileManager.default.moveItem(at: file(of: found.name), to: file(of: new))
            }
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
            return found.name
        }
    }

    private func exchange(naming spots: [String] = [], _ next: (Config, SetupScan) throws -> (name: String, part: Config)?) throws -> String {
        try lock.hold {
            var used = ""
            try config.change { now in
                let scan = scan(inUse: now.setup)
                if now.setup == nil { now.arrangement.name(spots) }
                guard let (name, part) = try next(now, scan) else {
                    used = now.setup ?? ""
                    return
                }
                let left = now.setup ?? Self.firstName
                guard left.caseInsensitiveCompare(name) != .orderedSame else {
                    throw SpotError.failed(1, "Openspot names what you have now \(left). Pick another name for the new setup.")
                }
                try write(now.setupPart, as: left)
                now.takeSetup(of: part)
                now.set(setup: name)
                used = name
            }
            let left = file(of: used)
            if FileManager.default.fileExists(atPath: left.path) { try FileManager.default.removeItem(at: left) }
            return used
        }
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

    private func check(_ name: String) throws {
        guard !name.isEmpty else { throw SpotError.failed(1, "A setup needs a name, such as `Work`.") }
        guard !name.contains("/"), !name.contains(":") else { throw SpotError.failed(1, "A setup's name cannot hold `/` or `:`. Pick a name such as `Work`.") }
        guard !name.hasPrefix(".") else { throw SpotError.failed(1, "A setup's name cannot start with `.`. Pick a name such as `Work`.") }
        guard name.rangeOfCharacter(from: .newlines) == nil else { throw SpotError.failed(1, "A setup's name cannot hold a new line. Pick a name such as `Work`.") }
    }
}
