import Foundation

public struct Manifest: Equatable, Sendable {
    public static let fileName = "spot.toml"
    public static let keys: Set<String> = [
        "protocol", "main", "build", "test", "title", "icon", "detail", "size", "keywords", "edits", "starts", "views", "uses", "places", "stay", "id", "files"
    ]
    public static let tables: Set<String> = [Setting.table, Action.table, Binding.table, Event.table, Triggers.table, usesKey, authorizeKey]
    static let usesKey = "uses"
    static let authorizeKey = "authorize"
    private static let typedTables: Set<String> = [Setting.table, Triggers.table, Binding.table, usesKey, authorizeKey]
    private static let namedTables: Set<String> = [Action.table, Event.table]
    static let appKeys: Set<String> = ["edits", "starts"]
    static let limit = 65_536
    static let scriptsTable = "scripts"
    static let mainKey = "main"
    static let protocolKey = "protocol"
    static let protocolMajor = 1
    static let stayKey = "stay"
    static let filesKey = "files"

    struct Script {
        var values: [String: [String]] = [:]
        var written: [String] = []
        var settings: [Setting] = []
        var actions: [Action] = []
        var bindings: [Binding] = []
        var events: [Event] = []
        var triggers = Triggers()
        var reasons: [String: String] = [:]
        var authorizedHosts: [AuthorizedHost: String] = [:]
        var sites: [String: String]?
        var spotsListed: [String: String]?
        var appCalls: [String: String]?

        mutating func take(_ table: [(String, ConfigDocument.Value?)]) throws {
            for (name, value) in table {
                let key = Manifest.path(name).joined(separator: ".")
                if key == Manifest.usesKey {
                    guard case .table(let pairs)? = value else { throw SpotError.fault(Manifest.usesFault) }
                    written.append(key)
                    try takeUses(pairs.sorted { $0.key < $1.key })
                    continue
                }
                if key == Manifest.stayKey, case .boolean = value {} else if key == Manifest.stayKey {
                    throw SpotError.fault("\(Manifest.fileName): stay takes true or false, such as stay = true.")
                }
                written.append(key)
                var texts = try Manifest.texts(key, value).filter { !$0.isEmpty }
                if key == Manifest.filesKey {
                    if let wrong = texts.first(where: { !$0.hasPrefix("/") && !$0.hasPrefix("~") }) {
                        throw SpotError.fault("\(Manifest.fileName): files takes folders that start with / or ~, such as files = [\"~/Library/Caches\"], and got \(wrong).")
                    }
                    texts = texts.map { $0 == Sandbox.anywhere ? $0 : NSString(string: $0).expandingTildeInPath }
                }
                values[key, default: []] += texts
            }
        }

        mutating func takeListed(_ use: String, _ entries: [(String, ConfigDocument.Value?)]) throws {
            guard use != SpotUse.network.rawValue else { return try takeSites(entries) }
            if !(values[Manifest.usesKey] ?? []).contains(use) { values[Manifest.usesKey, default: []].append(use) }
            var kept: [String: String] = [:]
            for (key, value) in entries {
                guard case .string(let why)? = value else { throw SpotError.fault(Manifest.listedFault(use)) }
                kept[Manifest.path(key).joined(separator: ".")] = why
            }
            if use == SpotUse.spots.rawValue { spotsListed = kept } else { appCalls = kept }
        }

        mutating func takeSites(_ entries: [(String, ConfigDocument.Value?)]) throws {
            if !(values[Manifest.usesKey] ?? []).contains(SpotUse.network.rawValue) { values[Manifest.usesKey, default: []].append(SpotUse.network.rawValue) }
            var kept = sites ?? [:]
            for (key, value) in entries {
                guard let host = AuthorizedHost(text: Manifest.path(key).joined(separator: ".")) else { throw SpotError.fault(Manifest.sitesFault) }
                switch value {
                case .string(let why)?:
                    kept[host.text] = why
                case .table(let fields)?:
                    guard fields.keys.allSatisfy({ ["why", "authorize"].contains($0) }) else { throw SpotError.fault(Manifest.sitesFault) }
                    var why = ""
                    if let given = fields["why"] {
                        guard case .string(let text) = given else { throw SpotError.fault(Manifest.sitesFault) }
                        why = text
                    }
                    kept[host.text] = why
                    switch fields["authorize"] {
                    case .boolean(true)?: authorizedHosts[host] = why
                    case .boolean(false)?, nil: break
                    default: throw SpotError.fault(Manifest.sitesFault)
                    }
                default:
                    throw SpotError.fault(Manifest.sitesFault)
                }
            }
            sites = kept
        }

        mutating func takeUses(_ pairs: [(String, ConfigDocument.Value?)]) throws {
            for (use, value) in pairs {
                if Manifest.listedUses.contains(use), case .table(let entries)? = value {
                    try takeListed(use, entries.sorted { $0.key < $1.key }.map { ($0.key, $0.value) })
                    continue
                }
                guard case .string(let reason)? = value else { throw SpotError.fault(Manifest.usesFault) }
                values[Manifest.usesKey, default: []].append(use)
                if !reason.isEmpty { reasons[use] = reason }
            }
        }
    }

    static let listedUses: Set<String> = [SpotUse.network.rawValue, SpotUse.spots.rawValue, SpotUse.app.rawValue]

    static func listedFault(_ use: String) -> String {
        use == SpotUse.spots.rawValue
            ? "\(fileName): [uses.spots] is a table of the spots your spot reaches, each with why, such as \"clipboard-history\" = \"Opens your clipboard history.\""
            : "\(fileName): [uses.app] is a table of the openspot calls your spot makes, each with why, such as \"panel press\" = \"Presses the card you pick.\""
    }

    static let sitesFault = "\(fileName): [uses.network] is a table of the sites your spot reaches, each with why, such as \"api.example.com\" = \"Reads your usage.\", or { why = \"Reads your usage.\", authorize = true } to sign to it as the person."

    static let authorizeFault = "\(fileName): [authorize] moved into [uses.network]. Give the site { why = \"…\", authorize = true }, such as \"openspot.sh\" = { why = \"Reads your team's usage.\", authorize = true }."

    static let usesFault = "\(fileName): uses is a table of why your spot needs each use, such as [uses] with screen = \"Takes the picture you send.\""

    public let isWritten: Bool
    public let title: String?
    public let icon: String?
    public let detail: String?
    public let keywords: [String]
    public let size: String?
    public let edits: String?
    public let starts: String?
    public let views: [String]
    public let uses: [String]
    public let places: [String]?
    public let id: String?
    public let build: String?
    public let test: String?
    public let settings: [Setting]
    public let actions: [Action]
    public let bindings: [Binding]
    public let events: [Event]
    public let stay: Bool?
    public let triggers: Triggers
    public let reasons: [String: String]
    public let authorizedHosts: [AuthorizedHost: String]
    public let sites: [String: String]?
    public let spotsListed: [String: String]?
    public let appCalls: [String: String]?
    public let main: String?
    public let remoteSpot: RemoteSpot?
    let localKeys: [String]
    public let protocolVersion: String?
    private let written: [String]
    let hasScripts: Bool
    private let scripts: [String: Manifest]
    private let folderStem: String?
    let fault: String?

    public init(text: String?, folder: String) {
        let name = (folder as NSString).lastPathComponent
        let folderStem = (name as NSString).pathExtension == SpotPackage.fileExtension ? (name as NSString).deletingPathExtension : nil
        do {
            guard (text?.utf8.count ?? 0) <= Self.limit else {
                throw SpotError.fault("\(Self.fileName) is over \(Self.limit / 1024) KB. Keep it shorter.")
            }
            var scripts = try text.map(Self.scripts) ?? [:]
            let top = scripts.removeValue(forKey: "") ?? Script()
            try top.checkRemoteSpot()
            let others = scripts.mapValues { Manifest($0, scripts: [:], isWritten: true, folderStem: nil, fault: nil) }
            self.init(top, scripts: others, isWritten: text != nil, folderStem: folderStem, fault: nil)
        } catch {
            self.init(Script(), scripts: [:], isWritten: text != nil, folderStem: folderStem, fault: (error as? SpotError)?.reason ?? String(describing: error))
        }
    }

    public init(folder: URL) {
        let file = try? FileHandle(forReadingFrom: folder.appendingPathComponent(Self.fileName))
        defer { try? file?.close() }
        let data = file.map { (try? $0.read(upToCount: Self.limit + 1)) ?? Data() }
        self.init(text: data.map { String(decoding: $0, as: UTF8.self) }, folder: folder.path)
    }

    public init(beside script: URL) {
        self.init(folder: script.deletingLastPathComponent())
    }

    private init(_ parsed: Script, scripts: [String: Manifest], isWritten: Bool, folderStem: String?, fault: String?) {
        let remote = parsed.remoteSpot
        let script = remote == nil ? parsed : parsed.withoutLocalKeys
        let text = { (key: String) in script.values[key]?.first }
        let list = { (key: String) in script.values[key] ?? [] }
        self.remoteSpot = remote
        localKeys = remote == nil ? [] : parsed.localKeys
        self.isWritten = isWritten
        title = text("title")
        icon = text("icon")
        detail = text("detail")
        keywords = list("keywords").filter { !$0.isEmpty }
        size = text("size")
        edits = text("edits")
        starts = text("starts")
        views = list("views")
        uses = list(Self.usesKey)
        places = script.written.contains("places") ? list("places") : nil
        id = text("id")
        build = text("build")
        test = text("test")
        settings = script.settings + (script.written.contains(Self.filesKey) ? [Setting(Parameter(files: list(Self.filesKey)))] : [])
        actions = script.actions
        bindings = script.bindings
        events = script.events
        stay = text(Self.stayKey).flatMap(Bool.init)
        triggers = script.triggers
        reasons = script.reasons
        authorizedHosts = script.authorizedHosts
        sites = script.sites
        spotsListed = script.spotsListed
        appCalls = script.appCalls
        main = text(Self.mainKey)
        protocolVersion = text(Self.protocolKey)
        written = script.written
        hasScripts = !scripts.isEmpty
        self.scripts = scripts
        self.folderStem = folderStem
        self.fault = fault
    }

    public func describes(_ script: String) -> Bool {
        fault != nil || key(of: script) != nil
    }

    public func script(_ script: String) throws -> Manifest {
        if let fault { throw SpotError.fault("\(SpotFile.name(of: URL(fileURLWithPath: script))) cannot load: \(fault)") }
        guard let key = key(of: script) else { return Manifest(text: nil, folder: "") }
        return key.isEmpty ? self : scripts[key] ?? Manifest(text: nil, folder: "")
    }

    public func script(_ script: URL) throws -> Manifest {
        try self.script(script.lastPathComponent)
    }

    func unknownKeys(isApp: Bool) -> [String] {
        let top = written.filter { !Self.keys.contains($0) || !isApp && Self.appKeys.contains($0) } + (hasScripts && !isApp ? [Self.scriptsTable] : [])
        let tables = settings.flatMap(\.parameter.skipped) + (isApp ? actions : actions.map(\.withoutAppKeys)).flatMap(\.skipped) + bindings.flatMap(\.skipped) + events.flatMap { $0.values.flatMap(\.skipped) } + triggers.skipped
        var seen = Set<String>()
        return (top + tables).filter { seen.insert($0).inserted }
    }

    func isTop(_ script: String) -> Bool {
        key(of: script) == ""
    }

    func scriptName(of file: String) -> String? {
        guard let key = key(of: file) else { return nil }
        return key.isEmpty ? id ?? folderStem : key
    }

    var namesNoMain: Bool {
        fault == nil && main == nil && !hasScripts
    }

    private func key(of script: String) -> String? {
        let file = (script as NSString).lastPathComponent
        let stem = (file as NSString).deletingPathExtension
        if file == (remoteSpot == nil ? main : Self.fileName) { return "" }
        if let named = scripts.first(where: { $0.value.main == file })?.key { return named }
        return scripts[stem]?.main == nil && scripts[stem] != nil ? stem : nil
    }

    private static func scripts(_ text: String) throws -> [String: Script] {
        let document: ConfigDocument
        do {
            document = try ConfigDocument(text: text)
        } catch {
            throw SpotError.fault("\(fileName), \((error as? SpotError)?.reason ?? String(describing: error))")
        }
        var top = Script()
        try top.take(document.keys.map { ($0, document.values[$0]) })
        top.written += document.tables.map(\.name)
        var scripts = ["": top]
        for section in document.sections {
            var path = Self.path(section.name)
            var name = ""
            if path.first == scriptsTable, path.count > 1 {
                name = path[1]
                path.removeFirst(2)
            }
            var script = scripts[name] ?? Script()
            let heading = "[\(section.name)]"
            var table = Script()
            let isTyped = path.count == 1 && typedTables.contains(path[0]) || path.count == 2 && namedTables.contains(path[0]) || path.count == 2 && path[0] == usesKey && listedUses.contains(path[1])
            if !isTyped { try table.take(section.keys.map { ($0, section[$0]) }) }
            if path == [Setting.table] {
                script.settings += try section.keys.map { key in
                    guard Setting.isKey(key) else { throw SpotError.fault("\(fileName): \(heading) has a key with a space: \(key).") }
                    return Setting(try Parameter(name: key, value: section[key], keys: Parameter.settingKeys, place: "\(heading) \(key)"))
                }
            } else if path == [usesKey] {
                script.written.append(usesKey)
                try script.takeUses(section.keys.map { ($0, section[$0]) })
            } else if path.count == 2, path[0] == usesKey, listedUses.contains(path[1]) {
                script.written.append(usesKey)
                try script.takeListed(path[1], section.keys.map { ($0, section[$0]) })
            } else if path == [authorizeKey] {
                throw SpotError.fault(authorizeFault)
            } else if path == [Binding.table] {
                script.bindings += try section.keys.map { try Binding(name: $0, value: section[$0], section: heading) }
            } else if path.count == 2, path[0] == Event.table {
                script.events.append(try Event(name: path[1], section: heading, table: section))
            } else if path == [Triggers.table] {
                script.triggers = try Triggers(section: heading, table: section)
            } else if path.count == 2, path[0] == Action.table {
                script.actions.append(try Action(id: path[1], section: heading, table: section))
            } else if path.isEmpty {
                script.values.merge(table.values) { $0 + $1 }
                script.reasons.merge(table.reasons) { own, _ in own }
                script.written += table.written
            } else {
                script.written.append(path[0])
            }
            scripts[name] = script
        }
        return scripts
    }

    private static func texts(_ key: String, _ value: ConfigDocument.Value?) throws -> [String] {
        switch value {
        case .string(let text): [text]
        case .boolean(let isOn): [String(isOn)]
        case .integer(let number): [String(number)]
        case .number(let number): [String(number)]
        case .strings(let items): items
        case .table, nil: throw SpotError.fault("\(fileName): \(key) holds a table. Write a text, such as \(key) = \"…\", or a list of texts.")
        }
    }

    static func path(_ name: String) -> [String] {
        var parts = [""]
        var quote: Character?
        for character in name {
            if character == quote {
                quote = nil
            } else if quote == nil, character == "\"" || character == "'" {
                quote = character
            } else if quote == nil, character == "." {
                parts.append("")
            } else {
                parts[parts.count - 1].append(character)
            }
        }
        return parts.map { $0.trimmingCharacters(in: .whitespaces) }
    }
}
