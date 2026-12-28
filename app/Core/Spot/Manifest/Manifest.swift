import Foundation

public struct Manifest: Equatable, Sendable {
    public static let fileName = "spot.toml"
    public static let keys: Set<String> = Set(shapes.keys)
    public static let tables: Set<String> = [Setting.table, Action.table, Binding.table, Event.table, Triggers.table, usesKey, authorsKey]
    static let usesKey = "uses"
    static let authorsKey = "authors"
    static let authorizeKey = "authorize"
    static let whyKey = "why"
    private static let typedTables: Set<String> = [Setting.table, Triggers.table, Binding.table, usesKey, authorizeKey, authorsKey]
    private static let namedTables: Set<String> = [Action.table, Event.table]
    static let appKeys: Set<String> = ["edits", "starts"]
    static let limit = 65_536
    static let scriptsTable = "scripts"
    static let mainKey = "main"
    static let protocolKey = "protocol"
    static let protocolMajor = 1
    static let stayKey = "stay"
    static let enabledKey = "enabled"
    static let menuBarKey = "menubar"
    static let sheetKey = "sheet"
    static let floatAtKey = "float-at"
    static let floatPlaces = ["pointer", "text-cursor"]
    static let floatSizeKey = "float-size"
    static let filesKey = "files"
    static let sizeKey = "size"
    static let macOSKey = "macos"
    static let macOSOfUndeclaredCode = MacVersion(major: 26)

    struct Script {
        var values: [String: [String]] = [:]
        var written: [String] = []
        var settings: [Setting] = []
        var floatKey: Trigger?
        var takesSound = false
        var actions: [Action] = []
        var bindings: [Binding] = []
        var events: [Event] = []
        var triggers = Triggers()
        var uses = UseReasons()
        var authorizedHosts: [AuthorizedHost: String] = [:]
        var listed: [SpotUse: [String: String]] = [:]
        var lists: Set<String> = []
        var authors: [String: String] = [:]

        mutating func take(_ table: [(String, ConfigDocument.Value?)]) throws {
            for (name, value) in table {
                let key = Manifest.path(name).joined(separator: ".")
                if key == Manifest.usesKey {
                    guard case .table(let pairs)? = value else { throw SpotError.fault(Manifest.usesFault) }
                    written.append(key)
                    try takeUses(pairs.sorted { $0.key < $1.key })
                    continue
                }
                if key == Manifest.authorsKey { throw SpotError.fault(Manifest.authorsFault) }
                if let fault = Manifest.shapes[key]?.fault(of: value, as: key) { throw SpotError.fault("\(Manifest.fileName): \(fault)") }
                written.append(key)
                if case .strings = value { lists.insert(key) }
                var texts = try Manifest.texts(key, value).filter { !$0.isEmpty }
                if Manifest.shapes[key] == .folders {
                    if let wrong = texts.first(where: { !$0.hasPrefix("/") && !$0.hasPrefix("~") }) {
                        throw SpotError.fault("\(Manifest.fileName): files takes folders that start with / or ~, such as files = [\"~/Library/Caches\"], and got \(wrong).")
                    }
                    texts = texts.map { $0 == Sandbox.home ? $0 : NSString(string: $0).expandingTildeInPath }
                }
                values[key, default: []] += texts
            }
        }

        mutating func takeListed(_ use: SpotUse, _ entries: [(String, ConfigDocument.Value?)]) throws {
            uses.list(use)
            var kept = listed[use] ?? [:]
            for (key, value) in entries {
                let name = Manifest.path(key).joined(separator: ".")
                let namesSites = Spot.siteUses.contains(use)
                let host = namesSites ? AuthorizedHost(text: name) : nil
                if namesSites, host == nil { throw SpotError.fault(Manifest.listedFault(use)) }
                switch value {
                case .string(let why)?:
                    kept[host?.text ?? name] = why
                case .table(let fields)? where use == .network:
                    guard let host, fields.keys.allSatisfy({ [Manifest.whyKey, Manifest.authorizeKey].contains($0) }) else { throw SpotError.fault(Manifest.listedFault(use)) }
                    var why = ""
                    if let given = fields[Manifest.whyKey] {
                        guard case .string(let text) = given else { throw SpotError.fault(Manifest.listedFault(use)) }
                        why = text
                    }
                    kept[host.text] = why
                    switch fields[Manifest.authorizeKey] {
                    case .boolean(true)?: authorizedHosts[host] = why
                    case .boolean(false)?, nil: break
                    default: throw SpotError.fault(Manifest.listedFault(use))
                    }
                default:
                    throw SpotError.fault(Manifest.listedFault(use))
                }
            }
            listed[use] = kept
        }

        mutating func takeUses(_ pairs: [(String, ConfigDocument.Value?)]) throws {
            for (use, value) in pairs {
                if let listedUse = SpotUse(word: use), Manifest.listedUses.contains(listedUse), case .table(let entries)? = value {
                    try takeListed(listedUse, entries.sorted { $0.key < $1.key }.map { ($0.key, $0.value) })
                    continue
                }
                try uses.take(use, value, fault: SpotError.fault(Manifest.usesFault))
            }
        }
    }

    static let listedUses: Set<SpotUse> = [.network, .open, .spots, .app]

    static func listedFault(_ use: SpotUse) -> String {
        switch use {
        case .network: "\(fileName): [uses.network] is a table of the sites your spot reaches, each with why, such as \"api.example.com\" = \"Reads your usage.\", or { why = \"Reads your usage.\", authorize = true } to sign to it as the person."
        case .open: "\(fileName): [uses.open] is a table of the sites whose pages your spot opens, each with why, such as \"github.com\" = \"Opens your repo.\""
        case .spots: "\(fileName): [uses.spots] is a table of the spots your spot reaches, each with why, such as \"clipboard\" = \"Opens your clipboard.\""
        default: "\(fileName): [uses.app] is a table of the openspot calls your spot makes, each with why, such as \"panel press\" = \"Presses the card you pick.\""
        }
    }

    static let authorizeFault = "\(fileName): [authorize] moved into [uses.network]. Give the site { why = \"…\", authorize = true }, such as \"openspot.sh\" = { why = \"Reads your team's usage.\", authorize = true }."

    static let authorsFault = "\(fileName): [authors] gives each author's account ID, such as alice = \"5e29…cd51\", 64 characters of 0–9 and a–f. `openspot author add` writes it."

    static let usesFault = "\(fileName): uses is a table of why your spot needs each use, such as [uses] with screen = \"Takes the picture you send.\""

    public let isWritten: Bool
    public let title: String?
    public let icon: String?
    public let detail: String?
    public let keywords: [String]
    public let sizes: [String]
    public let offersSizes: Bool
    public let edits: String?
    public let starts: String?
    public let views: [String]
    public let uses: UseReasons
    public let places: [String]?
    public let id: String?
    public let build: String?
    public let test: String?
    public let settings: [Setting]
    public let actions: [Action]
    public let bindings: [Binding]
    public let events: [Event]
    public let stay: Bool?
    public let enabled: Bool?
    public let menuBar: Bool?
    public let sheet: Bool?
    public let floatAt: String?
    public let floatKey: Trigger?
    public let takesSound: Bool
    public let floatSize: CGSize?
    public let triggers: Triggers
    public let authorizedHosts: [AuthorizedHost: String]
    public let listed: [SpotUse: [String: String]]
    public let authors: [String: String]
    public let main: String?
    public let remoteSpot: RemoteSpot?
    let localKeys: [String]
    public let protocolVersion: String?
    let macOS: MacVersion?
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
        sizes = list(Self.sizeKey)
        offersSizes = script.lists.contains(Self.sizeKey)
        edits = text("edits")
        starts = text("starts")
        views = list("views")
        uses = script.uses
        places = script.written.contains("places") ? list("places") : nil
        id = text("id")
        build = text("build")
        test = text("test")
        settings = script.settings + (script.written.contains(Self.filesKey) ? [Setting(Parameter(files: list(Self.filesKey)))] : [])
        actions = script.actions
        bindings = script.bindings
        events = script.events
        stay = text(Self.stayKey).flatMap(Bool.init)
        enabled = text(Self.enabledKey).flatMap(Bool.init)
        menuBar = text(Self.menuBarKey).flatMap(Bool.init)
        sheet = text(Self.sheetKey).flatMap(Bool.init)
        floatAt = text(Self.floatAtKey)
        takesSound = script.takesSound
        floatKey = sheet == false ? nil : script.floatKey
        floatSize = text(Self.floatSizeKey).flatMap(Self.frame(of:))
        triggers = script.triggers
        authorizedHosts = script.authorizedHosts
        listed = script.listed
        authors = script.authors
        main = text(Self.mainKey)
        protocolVersion = text(Self.protocolKey)
        macOS = text(Self.macOSKey).flatMap(MacVersion.init)
        written = script.written
        hasScripts = !scripts.isEmpty
        self.scripts = scripts
        self.folderStem = folderStem
        self.fault = fault
    }

    var neededMacOS: MacVersion {
        max(macOS ?? (build == nil && views.isEmpty ? .oldest : Self.macOSOfUndeclaredCode), .oldest)
    }

    func neededMacOS(ofView path: String) -> MacVersion {
        ([self] + scripts.values).first { $0.views.contains(path) }?.neededMacOS ?? Self.macOSOfUndeclaredCode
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
            let isTyped = path.count == 1 && typedTables.contains(path[0]) || path.count == 2 && namedTables.contains(path[0]) || path.count == 2 && path[0] == usesKey && SpotUse(word: path[1]).map(listedUses.contains) == true
            if !isTyped { try table.take(section.keys.map { ($0, section[$0]) }) }
            if path == [Setting.table] {
                let float = GlobalKey.Act.float.setting
                if section.keys.contains(float) {
                    guard case .table(let fields)? = section[float], fields.count == 1, case .string(let text)? = fields["default"], let key = Trigger(text: text) else {
                        throw SpotError.fault("\(fileName): \(heading) \(float) takes only the key it starts with, such as \(float) = { default = \"option+cmd+v\" }.")
                    }
                    script.floatKey = key
                }
                let sound = AppSetting.sound.rawValue
                let asksForSound = if case .table(let fields)? = section[sound] { fields.isEmpty } else { false }
                if asksForSound { script.takesSound = true }
                script.settings += try section.keys.filter { $0 != float && !(asksForSound && $0 == sound) }.map { key in
                    guard Setting.isKey(key) else { throw SpotError.fault("\(fileName): \(heading) has a key with a space: \(key).") }
                    return Setting(try Parameter(name: key, value: section[key], keys: Parameter.settingKeys, place: "\(heading) \(key)"))
                }
            } else if path == [usesKey] {
                script.written.append(usesKey)
                try script.takeUses(section.keys.map { ($0, section[$0]) })
            } else if path.count == 2, path[0] == usesKey, let use = SpotUse(word: path[1]), listedUses.contains(use) {
                script.written.append(usesKey)
                try script.takeListed(use, section.keys.map { ($0, section[$0]) })
            } else if path == [authorsKey] {
                for key in section.keys {
                    guard case .string(let account)? = section[key], AccountChain.isID(account) else { throw SpotError.fault(authorsFault) }
                    script.authors[Self.path(key).joined(separator: ".")] = account
                }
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
                script.uses.add(table.uses)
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
