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
    public private(set) var setup: String?
    public private(set) var theme: String?
    public private(set) var panel = PanelLayout()
    public private(set) var restoreWithin = Self.restoreTimes[1].name
    public private(set) var undoWithin = Self.undoTimes[0].name
    public private(set) var registries: [String]?
    public private(set) var spotServers: [KeptSpotServer] = []
    public private(set) var defaultStore: StoreAddress?
    public private(set) var stores: [StoreAddress] = []
    public private(set) var alertsServer: String?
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
        let known = ["spots", "keys", "settings", KeptAction.table, KeptSpotServer.table, "stores", SearchChoices.hiddenTable]
        let names = Array(document.values.keys) + Set(document.tables.map(\.name)) + document.sections.map(\.name)
        let values = AppSetting.allCases.filter(\.isInConfig).map(\.rawValue) + ["careful", "browsers", "columns", SearchChoices.orderKey, ActionOrder.section, Self.setupKey]
        for key in names.sorted() where !(values + Self.gone + known).contains(key) {
            faults.append("config.toml: \(key) is not a setting.")
        }
        arrangement = SpotChoices(choices: document.tables(named: "spots").compactMap { choice(of: $0) })
        keys = document.tables(named: "keys").compactMap { key(of: $0) }
        settings = document.tables(named: "settings").compactMap { setting(of: $0) }
        actions = document.tables(named: KeptAction.table).compactMap { table in
            KeptAction(table) ?? unread(table, "config.toml: an action needs a spot and an id.")
        }
        spotServers = document.tables(named: KeptSpotServer.table).compactMap { table in
            KeptSpotServer(table) ?? unread(table, "config.toml: a spot server needs a host, such as \"example.com\".")
        }
        for table in document.tables(named: "stores") {
            guard let store = store(of: table) else { continue }
            if case .boolean(true)? = table["default"] { defaultStore = store } else { stores.append(store) }
        }
        for (old, new) in Self.merged { merge(old, into: new) }
        search = SearchChoices(document: document, faults: &faults, unread: &kept.tables)
        actionOrder = ActionOrder(document: document, faults: &faults)
        kept.tables += document.tables.filter { !known.contains($0.name) }
        panelKey = shortcut(document, .panelKey, or: .standard)
        fixKey = shortcut(document, .fixKey, or: .fix)
        switch document.values[Self.setupKey] {
        case .string(let name)?: setup = name
        case nil: break
        default: faults.append("config.toml: setup is the name of a setup, such as \"Work\".")
        }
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
        switch document.values[AppSetting.registries.rawValue] {
        case .strings(let domains)?: registries = domains
        case .string(let domain)?: registries = [domain]
        case nil: break
        default: fault(.registries, "is a list of domains, such as [\"openspot.sh\"].")
        }
        switch document.values[AppSetting.alertsServer.rawValue] {
        case .string(let address)? where ServerAddress.api(address) != nil: alertsServer = ServerAddress.api(address)
        case nil: break
        default: fault(.alertsServer, "is an https address, or an http address on localhost, such as \"https://api.example.com\".")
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
        document.tables = arrangement.tables + keys.map(\.table) + settings.map(\.table) + actions.map(\.table) + spotServers.map(\.table) + ([defaultStore].compactMap { $0?.table(isDefault: true) } + stores.map { $0.table(isDefault: false) }) + search.tables + kept.tables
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

    private static let setupKey = "setup"
    private static let setupSpot = "openspot/setups"
    private static let setupTables: Set<String> = ["spots", "keys", "settings", KeptAction.table]

    public mutating func set(setup name: String) {
        setup = name
        kept.set(Self.setupKey, to: .string(name))
    }

    var setupPart: Config {
        var part = Config()
        part.takeSetup(of: self)
        return part
    }

    mutating func forget(where isGone: (String) -> Bool) {
        arrangement.forget(where: isGone)
        keys.removeAll { isGone($0.spot) }
        settings.removeAll { isGone($0.spot) }
    }

    mutating func rename(spot old: String, to new: String) {
        arrangement.rename(old, to: new)
        keys = keys.map { $0.spot == old ? GlobalKey(spot: new, act: $0.act, trigger: $0.trigger) : $0 }
        settings = settings.map { $0.spot == old ? KeptSetting(spot: new, key: $0.key, value: $0.value) : $0 }
    }

    var sent: Config {
        var sent = Config()
        sent.arrangement = arrangement
        sent.keys = keys
        for setting in settings where setting.key == ReservedSetting.enabled { sent.set(setting: setting.key, of: setting.spot, to: setting.value) }
        if let theme { sent.set(theme: theme) }
        sent.set(columns: panel.columns)
        return sent
    }

    func isOn(_ spot: Spot) -> Bool {
        spot.isOn(by: setting(ReservedSetting.enabled, of: spot.id))
    }

    func missing(from installed: Set<String>) -> [String] {
        arrangement.choices.filter { $0.isOnPanel == true && !installed.contains($0.id) && setting(ReservedSetting.enabled, of: $0.id) != "false" }.map(\.id)
    }

    mutating func takeSetup(of other: Config) {
        arrangement = other.arrangement
        let shared = keys.filter { $0.spot == Self.setupSpot }
        let taken = Set(shared.map(\.trigger))
        keys = shared + other.keys.filter { $0.spot != Self.setupSpot && !taken.contains($0.trigger) }
        settings = other.settings
        actions = other.actions
        theme = other.theme
        panel = other.panel
        for key in [AppSetting.theme.rawValue, "columns"] {
            if let value = other.kept.values[key] { kept.set(key, to: value) } else { kept.remove(key) }
        }
        kept.tables = kept.tables.filter { !Self.setupTables.contains($0.name) } + other.kept.tables.filter { Self.setupTables.contains($0.name) }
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

    public mutating func set(registries domains: [String]) {
        registries = domains
        kept.set(AppSetting.registries.rawValue, to: .strings(domains))
    }

    public mutating func set(stores: [StoreAddress]) {
        self.stores = stores
    }

    public mutating func set(alertsServer address: String?) {
        alertsServer = address
        if let address { kept.set(AppSetting.alertsServer.rawValue, to: .string(address)) } else { kept.remove(AppSetting.alertsServer.rawValue) }
    }

    var authorizedSpotServers: Set<AuthorizedHost> {
        Set(spotServers.filter(\.authorizes).map(\.host))
    }

    mutating func keep(_ spotServer: KeptSpotServer) {
        if let at = spotServers.firstIndex(where: { $0.host == spotServer.host }) { spotServers[at] = spotServer } else { spotServers.append(spotServer) }
    }

    mutating func forget(spotServer host: AuthorizedHost) {
        spotServers.removeAll { $0.host == host }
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
