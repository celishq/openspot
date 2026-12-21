import Foundation

public struct Config: Equatable, Sendable {
    public enum Section: Hashable, Sendable {
        case keys
        case spots
        case settings
        case columns
        case search
        case rest
    }

    public private(set) var panelKey: Shortcut? = .standard
    public private(set) var fixKey: Shortcut? = .fix
    public private(set) var faults: [String] = []
    public var arrangement = SpotChoices()
    public var keys: [GlobalKey] = []
    public private(set) var settings: [KeptSetting] = []
    public internal(set) var actions: [KeptAction] = []
    public private(set) var theme: String?
    public private(set) var panel = PanelLayout()
    public private(set) var restoreWithin = Self.restoreTimes[1].name
    public private(set) var undoWithin = Self.undoTimes[0].name
    public private(set) var registries: [String]?
    private var addresses: [OpenspotServer: String] = [:]
    public private(set) var servers: [KeptServer] = []
    public private(set) var stores: [StoreAddress] = []
    public private(set) var openspotServers: [ListedServer] = []
    public private(set) var chosenServer: String?
    public private(set) var search = SearchChoices()
    public private(set) var actionOrder = ActionOrder()
    private(set) var browsers = Browser.builtIn
    public private(set) var isReadable = true
    private var kept = ConfigDocument()

    public init() {}

    public init(text: String) {
        do {
            self.init(document: try ConfigDocument(text: text))
        } catch {
            self.init(unreadable: (error as? SpotError)?.reason ?? String(describing: error))
        }
    }

    public init(unreadable reason: String) {
        isReadable = false
        panelKey = nil
        faults = ["config.toml: \(reason)"]
    }

    private static let gone = ["left_panel", "right_panel"]

    public init(document: ConfigDocument) {
        kept = document
        kept.tables = []
        Self.gone.forEach { kept.remove($0) }
        let known = ["spots", "keys", "settings", KeptAction.table, KeptServer.table, ListedServer.table, "stores", SearchChoices.hiddenTable]
        let names = Array(document.values.keys) + Set(document.tables.map(\.name)) + document.sections.map(\.name)
        let values = AppSetting.allCases.filter(\.isInConfig).map(\.rawValue) + Self.oldServerKeys + ["careful", "browsers", "columns", SearchChoices.orderKey, ActionOrder.section]
        for key in names.sorted() where !(values + Self.gone + known).contains(key) {
            faults.append("config.toml: \(key) is not a setting.")
        }
        arrangement = SpotChoices(choices: document.tables(named: "spots").compactMap { choice(of: $0) })
        keys = document.tables(named: "keys").compactMap { key(of: $0) }
        settings = document.tables(named: "settings").compactMap { setting(of: $0) }
        actions = document.tables(named: KeptAction.table).compactMap { table in
            KeptAction(table) ?? unread(table, "config.toml: an action needs a spot and an id.")
        }
        servers = document.tables(named: KeptServer.table).compactMap { table in
            KeptServer(table) ?? unread(table, "config.toml: a server needs a host, such as \"example.com\".")
        }
        for table in document.tables(named: ListedServer.table) {
            guard let server = ListedServer(table) else {
                faults.append("config.toml: a server needs an address, such as \"example.com\".")
                continue
            }
            openspotServers.append(server)
            if case .boolean(true)? = table["chosen"] { chosenServer = server.address }
        }
        var marked: StoreAddress?
        for table in document.tables(named: "stores") {
            guard let store = store(of: table) else { continue }
            if case .boolean(true)? = table["default"] { marked = store } else { stores.append(store) }
        }
        for (old, new) in Self.merged { merge(old, into: new) }
        search = SearchChoices(document: document, faults: &faults, unread: &kept.tables)
        actionOrder = ActionOrder(document: document, faults: &faults)
        kept.tables += document.tables.filter { !known.contains($0.name) }
        panelKey = shortcut(document, .panelKey, or: .standard)
        fixKey = shortcut(document, .fixKey, or: .fix)
        switch document.values[AppSetting.theme.rawValue] {
        case .string(let name)?: theme = name
        case nil: break
        default: fault(.theme, "is the name of a theme, such as \"Openspot\".")
        }
        for table in document.sections where table.name == "browsers" {
            for key in table.keys {
                let id = Manifest.path(key).joined(separator: ".")
                guard case .string(let word)? = table[key], let family = Browser.Family(rawValue: word) else {
                    faults.append("config.toml: " + Browser.familyFault(of: id))
                    continue
                }
                if let place = browsers.firstIndex(where: { $0.bundleID == id }) {
                    browsers[place] = browsers[place].family(family)
                } else {
                    browsers.append(Browser(bundleID: id, family: family))
                }
            }
        }
        switch document.values[AppSetting.restore.rawValue] {
        case .string(let name)? where Self.restoreTimes.contains(where: { $0.name == name }): restoreWithin = name
        case nil: break
        default: fault(.restore, "is \(Self.restoreTimes.map { "\"\($0.name)\"" }.joined(separator: ", ")).")
        }
        switch document.values[AppSetting.undo.rawValue] {
        case .string(let name)? where Self.undoTimes.contains(where: { $0.name == name }): undoWithin = name
        case nil: break
        default: fault(.undo, "is \(Self.undoTimes.map { "\"\($0.name)\"" }.joined(separator: ", ")).")
        }
        switch document.values[Self.registriesKey] {
        case .strings(let domains)?: registries = domains
        case .string(let domain)?: registries = [domain]
        case nil: break
        default: faults.append("config.toml: \(Self.registriesKey) is a list of domains, such as [\"openspot.sh\"].")
        }
        for server in OpenspotServer.allCases {
            switch document.values[server.key] {
            case .string(let address)? where server.normalized(address) != nil: addresses[server] = server.normalized(address)
            case nil: break
            default: faults.append("config.toml: \(server.key) is \(server.kind), such as \"\(server.example)\".")
            }
        }
        if let marked {
            for (server, address) in [(OpenspotServer.relay, marked.relay), (.blossom, marked.blossom)] where addresses[server] == nil {
                addresses[server] = address
                kept.set(server.key, to: .string(address))
            }
        }
        switch document.values["columns"] {
        case .integer(let count)? where PanelLayout.widths.contains(count): panel = PanelLayout(columns: count)
        case nil: break
        default: faults.append("config.toml: columns is 4, 6 or 8.")
        }
    }

    private static let merged = ["clipboard-history": "clipboard"]

    private mutating func merge(_ old: String, into new: String) {
        guard settings.contains(where: { $0.spot == old }) || keys.contains(where: { $0.spot == old }) || arrangement.choices.contains(where: { $0.id == old }) || actions.contains(where: { $0.spot == old }) else { return }
        let taken = Set(settings.filter { $0.spot == old }.map(\.key)).union([ReservedSetting.enabled])
        settings = settings.compactMap { setting in
            if setting.spot == new, taken.contains(setting.key) { return nil }
            return setting.spot == old ? KeptSetting(spot: new, key: setting.key, value: setting.value) : setting
        }
        let acts = Set(keys.filter { $0.spot == old }.map(\.act))
        keys = keys.compactMap { key in
            if key.spot == new, acts.contains(key.act) { return nil }
            return key.spot == old ? GlobalKey(spot: new, act: key.act, trigger: key.trigger) : key
        }
        arrangement = SpotChoices(choices: arrangement.choices.filter { $0.id != old })
        actions.removeAll { $0.spot == old }
    }

    public var text: String {
        var document = kept
        document.tables = arrangement.tables + keys.map(\.table) + settings.map(\.table) + actions.map(\.table) + servers.map(\.table) + openspotServers.map { $0.table(isChosen: $0.address == chosenServer) } + stores.map(\.table) + search.tables + kept.tables
        return document.text
    }

    public func sections(differingFrom other: Config) -> Set<Section> {
        var sections = Set<Section>()
        var same = other
        if panelKey != other.panelKey || fixKey != other.fixKey || keys != other.keys { sections.insert(.keys) }
        if arrangement != other.arrangement || actions != other.actions { sections.insert(.spots) }
        if settings != other.settings { sections.insert(.settings) }
        if panel != other.panel { sections.insert(.columns) }
        if search != other.search { sections.insert(.search) }
        same.panelKey = panelKey
        same.fixKey = fixKey
        same.keys = keys
        same.arrangement = arrangement
        same.settings = settings
        same.actions = actions
        same.theme = theme
        same.panel = panel
        same.search = search
        same.kept = kept
        same.kept.tables = other.kept.tables
        if same != self { sections.insert(.rest) }
        return sections
    }

    public mutating func set(_ shortcut: Shortcut?, for name: String) {
        switch AppSetting(rawValue: name) {
        case .panelKey?: panelKey = shortcut
        case .fixKey?: fixKey = shortcut
        default: return
        }
        if let shortcut { kept.set(name, to: .string(shortcut.text)) } else { kept.remove(name) }
    }

    mutating func order(actions ids: [String]?, for type: Thing.ContentType) {
        actionOrder.set(ids, for: type)
        var table = kept.sections.first { $0.name == ActionOrder.section } ?? ConfigDocument.Table(ActionOrder.section)
        table[type.rawValue] = ids.map(ConfigDocument.Value.strings)
        if let index = kept.sections.firstIndex(where: { $0.name == ActionOrder.section }) {
            kept.sections[index] = table
        } else {
            kept.sections.append(table)
        }
    }

    public mutating func set(theme: String) {
        self.theme = theme
        kept.set(AppSetting.theme.rawValue, to: .string(theme))
    }

    public static let restoreTimes: [(name: String, seconds: TimeInterval)] = [("30 seconds", 30), ("90 seconds", Park.restoreTime), ("5 minutes", 300), ("1 hour", 3600)]

    public var restoreTime: TimeInterval {
        Self.restoreTimes.first { $0.name == restoreWithin }?.seconds ?? Park.restoreTime
    }

    public static let undoTimes: [(name: String, seconds: TimeInterval)] = [("5 seconds", 5), ("10 seconds", 10), ("20 seconds", 20), ("30 seconds", 30)]

    public var undoTime: TimeInterval {
        Self.undoTimes.first { $0.name == undoWithin }?.seconds ?? Self.undoTimes[0].seconds
    }

    public mutating func set(undoWithin name: String) {
        undoWithin = name
        kept.set(AppSetting.undo.rawValue, to: .string(name))
    }

    private static let registriesKey = "registries"
    private static let oldServerKeys = [registriesKey] + OpenspotServer.allCases.map(\.key)

    public func address(of server: OpenspotServer) -> String? {
        addresses[server]
    }

    func changesServers(from other: Config) -> Bool {
        openspotServers != other.openspotServers || chosenServer != other.chosenServer || addresses != other.addresses || stores != other.stores || registries != other.registries
    }

    public mutating func set(servers list: ServerList) {
        openspotServers = list.servers
        chosenServer = list.chosen.address
        addresses = [:]
        registries = nil
        stores = []
        Self.oldServerKeys.forEach { kept.remove($0) }
    }

    var authorizedServers: Set<AuthorizedHost> {
        Set(servers.filter(\.authorizes).map(\.host))
    }

    mutating func keep(_ server: KeptServer) {
        if let at = servers.firstIndex(where: { $0.host == server.host }) { servers[at] = server } else { servers.append(server) }
    }

    mutating func forget(server host: AuthorizedHost) {
        servers.removeAll { $0.host == host }
    }

    public mutating func set(restoreWithin name: String) {
        restoreWithin = name
        kept.set(AppSetting.restore.rawValue, to: .string(name))
    }

    mutating func change(search work: (inout SearchChoices) -> Void) {
        work(&search)
        if let order = search.order { kept.set(SearchChoices.orderKey, to: .strings(order)) }
    }

    public mutating func set(columns: Int) {
        panel = PanelLayout(columns: columns)
        kept.set("columns", to: .integer(columns))
    }

    public mutating func set(setting key: String, of spot: String, to value: String?) {
        let new = value.map { KeptSetting(spot: spot, key: key, value: $0) }
        if let place = settings.firstIndex(where: { $0.spot == spot && $0.key == key }) {
            settings.removeAll { $0.spot == spot && $0.key == key }
            if let new { settings.insert(new, at: place) }
        } else if let new {
            settings.append(new)
        }
    }

    public mutating func assign(_ trigger: Trigger?, to spot: String, act: GlobalKey.Act) {
        if trigger == .shake { keys.removeAll { $0.trigger == .shake && ($0.spot != spot || $0.act != act) } }
        let place = keys.firstIndex { $0.spot == spot && $0.act == act }
        let key = trigger.map { GlobalKey(spot: spot, act: act, trigger: $0) }
        switch (place, key) {
        case (let place?, let key?): keys[place] = key
        case (let place?, nil): keys.remove(at: place)
        case (nil, let key?): keys.append(key)
        case (nil, nil): break
        }
    }

    private mutating func unread<Value>(_ table: ConfigDocument.Table, _ fault: String) -> Value? {
        faults.append(fault)
        kept.tables.append(table)
        return nil
    }

    public func setting(_ key: String, of spot: String) -> String? {
        settings.first { $0.spot == spot && $0.key == key }?.value
    }

    private mutating func setting(of table: ConfigDocument.Table) -> KeptSetting? {
        guard case .string(let spot)? = table["spot"], case .string(let key)? = table["key"], case .string(let value)? = table["value"] else {
            return unread(table, "config.toml: a setting needs a spot, a key and a value.")
        }
        return KeptSetting(spot: spot, key: key, value: value)
    }

    private mutating func store(of table: ConfigDocument.Table) -> StoreAddress? {
        if case .string(let relay)? = table["relay"], case .string(let blossom)? = table["blossom"], let store = StoreAddress(text: "\(relay) \(blossom)") {
            return store
        } else {
            faults.append("config.toml: a store needs a relay, such as \"wss://relay.example.com\", and a blossom, such as \"https://blossom.example.com\".")
        }
        return nil
    }

    private mutating func fault(_ setting: AppSetting, _ rule: String) {
        faults.append("config.toml: \(setting.rawValue) \(rule)")
    }

    private mutating func shortcut(_ document: ConfigDocument, _ setting: AppSetting, or standard: Shortcut) -> Shortcut? {
        guard let value = document.values[setting.rawValue] else { return standard }
        if case .string(let text) = value, let shortcut = Shortcut(text: text) { return shortcut }
        let word = if case .string(let text) = value { text } else { "this value" }
        fault(setting, "cannot use \(word). Hold cmd, ctrl or option with a letter, a digit, a sign, an arrow, space, return or tab.")
        return nil
    }

    private mutating func key(of table: ConfigDocument.Table) -> GlobalKey? {
        guard case .string(let spot)? = table["spot"], case .string(let text)? = table["key"] else {
            return unread(table, "config.toml: a key needs a spot and a key.")
        }
        if let open = table["open"], open != .boolean(true) {
            return unread(table, "config.toml: the key of \(spot) takes open = true, or no open line.")
        }
        let act: GlobalKey.Act = if case .string(let command)? = table["command"] { .command(command) } else if table["open"] != nil { .open } else { .float }
        guard let trigger = Trigger(text: text) else {
            let name = if case .command(let command) = act { "\(spot) \(command)" } else { spot }
            return unread(table, "config.toml: \(name) cannot use \(text).")
        }
        return GlobalKey(spot: spot, act: act, trigger: trigger)
    }

    private mutating func choice(of table: ConfigDocument.Table) -> SpotChoices.Choice? {
        guard case .string(let id)? = table["id"] else {
            return unread(table, "config.toml: a spot needs an id.")
        }
        var choice = SpotChoices.Choice(id: id)
        if case .string(let name)? = table["size"] {
            choice.size = SpotSize(name: name)
            if choice.size == nil { faults.append("config.toml: \(id) cannot use the size \(name).") }
        }
        for (key, field) in SpotChoices.switches {
            if case .boolean(let isOn)? = table[key] { choice[keyPath: field] = isOn }
        }
        if case .string(let text)? = table["key"] {
            choice.key = ActionKey(text: text)
            if choice.key == nil { faults.append("config.toml: \(id) cannot use the key \(text).") }
        }
        switch table["places"] {
        case .table(let pairs)?:
            var cells: [Int: PanelCell] = [:]
            for (name, value) in pairs {
                guard let columns = Int(name), case .string(let text) = value, let cell = PanelCell(text: text) else {
                    faults.append("config.toml: \(id) places takes a row and a column for each width, such as places = { 4 = \"0 2\" }.")
                    continue
                }
                cells[columns] = cell
            }
            choice.cells = cells
        case nil: break
        default: faults.append("config.toml: \(id) places takes a row and a column for each width, such as places = { 4 = \"0 2\" }.")
        }
        switch table["commands"] {
        case .table(let pairs)?:
            var words: [String: String] = [:]
            for (name, value) in pairs {
                guard case .string(let word) = value else {
                    faults.append("config.toml: \(id) commands takes a word for each command, such as commands = { snooze = \"sz\" }, or \"\" to remove it.")
                    continue
                }
                words[name] = word
            }
            choice.commands = words
        case nil: break
        default: faults.append("config.toml: \(id) commands takes a word for each command, such as commands = { snooze = \"sz\" }, or \"\" to remove it.")
        }
        for key in table.keys.sorted() where !ReservedSetting.choiceKeys.union(["id", "size", "window", "letter", "key", "side", "places", "commands"]).contains(key) {
            faults.append("config.toml: \(key) is not a setting of a spot.")
        }
        return choice
    }
}
