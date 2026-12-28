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
    public internal(set) var setup = Setup()
    public private(set) var setupName: String?
    var sharedKeys: [GlobalKey] = []
    public private(set) var restoreWithin = Self.restoreTimes[1].name
    public private(set) var undoWithin = Self.undoTimes[0].name
    public private(set) var chime = Chime()
    public private(set) var registries: [String]?
    public private(set) var spotServers: [KeptSpotServer] = []
    public private(set) var defaultStore: StoreAddress?
    public private(set) var stores: [StoreAddress] = []
    public private(set) var channelsServer: String?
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

    private static let deprecatedKeys = ["left_panel", "right_panel"]

    public init(document: ConfigDocument) {
        kept = document
        kept.tables = []
        Self.deprecatedKeys.forEach { kept.remove($0) }
        let known = ["spots", "keys", "settings", KeptAction.table, KeptSpotServer.table, Wallpaper.table, "stores", SearchChoices.hiddenTable]
        let names = Array(document.values.keys) + Set(document.tables.map(\.name)) + document.sections.map(\.name)
        let values = AppSetting.allCases.filter(\.isInConfig).map(\.rawValue) + ["careful", "browsers", Self.columnsKey, SearchChoices.orderKey, ActionOrder.section, Self.setupKey, Alias.section]
        for key in names.sorted() where !(values + Self.deprecatedKeys + known).contains(key) {
            faults.append("config.toml: \(key) is not a setting.")
        }
        arrangement = SpotChoices(choices: document.tables(named: "spots").compactMap { choice(of: $0) })
        keys = document.tables(named: "keys").compactMap { key(of: $0) }
        settings = document.tables(named: "settings").compactMap { setting(of: $0) }
        actions = document.tables(named: KeptAction.table).compactMap { table in
            KeptAction(table) ?? unread(table, "config.toml: an action needs a spot and an id.")
        }
        setup.wallpapers = document.tables(named: Wallpaper.table).compactMap { table in
            Wallpaper(table) ?? unread(table, "config.toml: a wallpaper needs a display and a picture.")
        }
        spotServers = document.tables(named: KeptSpotServer.table).compactMap { table in
            KeptSpotServer(table) ?? unread(table, "config.toml: a spot server needs a host, such as \"example.com\".")
        }
        for table in document.tables(named: "stores") {
            guard let store = store(of: table) else { continue }
            if case .boolean(true)? = table["default"] { defaultStore = store } else { stores.append(store) }
        }
        for (old, new) in Self.deprecatedSpots { merge(old, into: new) }
        moveDeprecatedPlaces()
        search = SearchChoices(document: document, faults: &faults, unread: &kept.tables)
        actionOrder = ActionOrder(document: document, faults: &faults)
        kept.tables += document.tables.filter { !known.contains($0.name) }
        panelKey = shortcut(document, .panelKey, or: .standard)
        fixKey = shortcut(document, .fixKey, or: .fix)
        switch document.values[Self.setupKey] {
        case .string(let name)?: setupName = name
        case nil: break
        default: faults.append("config.toml: setup is the name of a setup, such as \"Work\".")
        }
        switch document.values[AppSetting.theme.rawValue] {
        case .string(let name)?: setup.theme = name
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
        switch document.values[AppSetting.sound.rawValue] {
        case .string(let text)? where Sound(text: text) != nil: chime.sound = Sound(text: text) ?? .standard
        case nil: break
        default: fault(.sound, "is the full path of an audio file, or one of \(Sound.names.joined(separator: ", ")).")
        }
        switch document.values[AppSetting.soundRepeat.rawValue] {
        case .string(let text)? where Chime.Repeat(rawValue: text) != nil: chime.repeats = Chime.Repeat(rawValue: text) ?? .once
        case nil: break
        default: fault(.soundRepeat, "is \(Chime.Repeat.allCases.map { "\"\($0.rawValue)\"" }.joined(separator: ", ")).")
        }
        switch document.values[AppSetting.registries.rawValue] {
        case .strings(let domains)?: registries = domains
        case .string(let domain)?: registries = [domain]
        case nil: break
        default: fault(.registries, "is a list of domains, such as [\"openspot.sh\"].")
        }
        switch document.values[AppSetting.channelsServer.rawValue] {
        case .string(let address)? where ServerAddress.api(address) != nil: channelsServer = ServerAddress.api(address)
        case nil: break
        default: fault(.channelsServer, "is an https address, or an http address on localhost, such as \"https://api.example.com\".")
        }
        switch document.values[Self.columnsKey] {
        case .integer(let count)? where PanelLayout.widths.contains(count): setup.columns = count
        case nil: break
        default: faults.append("config.toml: columns is 4, 6 or 8.")
        }
        setup.unread = kept.tables.filter { Setup.tables.contains($0.name) }
        kept.tables.removeAll { Setup.tables.contains($0.name) }
    }

    static let deprecatedMenuBar = "tray"
    private static let deprecatedChoices = [deprecatedMenuBar, "window", "letter", "side"]

    private mutating func moveDeprecatedPlaces() {
        for place in SpotPlace.allCases where place.onlyHides {
            for setting in settings where setting.key == place.key && setting.value == "false" && arrangement.chosen(place, of: setting.spot) == nil {
                arrangement.set(place, isOn: false, of: setting.spot)
            }
            settings.removeAll { $0.key == place.key }
        }
    }

    private static let deprecatedSpots = ["clipboard-history": "clipboard"]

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
        document.keep(setup.theme.map(ConfigDocument.Value.string), as: AppSetting.theme.rawValue) { if case .string = $0 { true } else { false } }
        document.keep(setup.columns.map(ConfigDocument.Value.integer), as: Self.columnsKey) { if case .integer(let count) = $0 { PanelLayout.widths.contains(count) } else { false } }
        document.tables = arrangement.tables + keys.map(\.table) + settings.map(\.table) + actions.map(\.table) + setup.wallpapers.map(\.table) + spotServers.map(\.table) + ([defaultStore].compactMap { $0?.table(isDefault: true) } + stores.map { $0.table(isDefault: false) }) + search.tables + setup.unread + kept.tables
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
        same.sharedKeys = sharedKeys
        same.setup = setup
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
        kept.change(section: ActionOrder.section) { $0[type.rawValue] = ids.map(ConfigDocument.Value.strings) }
    }

    private static let setupKey = "setup"
    private static let columnsKey = "columns"

    public mutating func set(setupName name: String?) {
        setupName = name
        if let name { kept.set(Self.setupKey, to: .string(name)) } else { kept.remove(Self.setupKey) }
    }

    public static let restoreTimes: [(name: String, seconds: TimeInterval)] = [("30 seconds", 30), ("90 seconds", Park.restoreTime), ("5 minutes", 300), ("1 hour", 3600)]

    public var restoreTime: TimeInterval {
        Self.restoreTimes.first { $0.name == restoreWithin }?.seconds ?? Park.restoreTime
    }

    public static let undoTimes: [(name: String, seconds: TimeInterval)] = [("5 seconds", 5), ("10 seconds", 10), ("20 seconds", 20), ("30 seconds", 30)]

    public var undoTime: TimeInterval {
        Self.undoTimes.first { $0.name == undoWithin }?.seconds ?? Self.undoTimes[0].seconds
    }

    func text(of setting: AppSetting) -> String? {
        switch setting {
        case .panelKey: (panelKey ?? .standard).text
        case .fixKey: (fixKey ?? .fix).text
        case .restore: restoreWithin
        case .undo: undoWithin
        case .sound: chime.sound.text
        case .soundRepeat: chime.repeats.rawValue
        case .channelsServer: channelsServer ?? ""
        default: nil
        }
    }

    public mutating func set(_ value: AppValue) {
        switch value {
        case .restore(let name):
            restoreWithin = name
            kept.set(AppSetting.restore.rawValue, to: .string(name))
        case .undo(let name):
            undoWithin = name
            kept.set(AppSetting.undo.rawValue, to: .string(name))
        case .sound(let sound):
            chime.sound = sound
            kept.set(AppSetting.sound.rawValue, to: .string(sound.text))
        case .soundRepeat(let repeats):
            chime.repeats = repeats
            kept.set(AppSetting.soundRepeat.rawValue, to: .string(repeats.rawValue))
        case .registries(let domains):
            registries = domains
            kept.set(AppSetting.registries.rawValue, to: .strings(domains))
        case .stores(let stores):
            self.stores = stores
        case .channelsServer(let address):
            channelsServer = address
            if let address { kept.set(AppSetting.channelsServer.rawValue, to: .string(address)) } else { kept.remove(AppSetting.channelsServer.rawValue) }
        }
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

    mutating func change(search work: (inout SearchChoices) -> Void) {
        let before = search.aliases
        work(&search)
        if let order = search.order { kept.set(SearchChoices.orderKey, to: .strings(order)) }
        if search.aliases != before { keep(search.aliases, over: before) }
    }

    private mutating func keep(_ aliases: [Alias], over before: [Alias]) {
        let gone = Set(before.map(\.word)).subtracting(aliases.map(\.word))
        kept.change(section: Alias.section) { table in
            for key in table.keys where Alias.word(ofKey: key).map(gone.contains) == true { table[key] = nil }
            for alias in aliases where !before.contains(alias) {
                table[table.keys.first { Alias.word(ofKey: $0) == alias.word } ?? alias.key] = alias.value
            }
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

    private mutating func setting(of table: ConfigDocument.Table) -> KeptSetting? {
        guard case .string(let spot)? = table["spot"], case .string(let key)? = table["key"], case .string(let value)? = table["value"] else {
            return unread(table, "config.toml: a setting needs a spot, a key and a value.")
        }
        return KeptSetting(spot: spot, key: key, value: value)
    }

    private mutating func store(of table: ConfigDocument.Table) -> StoreAddress? {
        if case .string(let relay)? = table["relay"], case .string(let blossom)? = table["blossom"], let store = StoreAddress(text: "\(relay) \(blossom)") {
            return store
        }
        return unread(table, "config.toml: a store needs a relay, such as \"wss://relay.example.com\", and a blossom, such as \"https://blossom.example.com\".")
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
        func keep(_ value: ConfigDocument.Value, as key: String, _ fault: String) {
            choice.unread[key] = value
            faults.append("config.toml: \(fault)")
        }
        if let value = table["size"] {
            if case .string(let name) = value, let size = SpotSize(name: name) { choice.size = size } else {
                keep(value, as: "size", "\(id) cannot use the size \(value.word).")
            }
        }
        if case .boolean(let isOn)? = table[Self.deprecatedMenuBar] { choice.isInMenuBar = isOn }
        for (key, field) in SpotChoices.switches {
            guard let value = table[key] else { continue }
            if case .boolean(let isOn) = value { choice[keyPath: field] = isOn } else {
                keep(value, as: key, "\(id) \(key) takes true or false.")
            }
        }
        if let value = table["desktop"] {
            let (read, rest) = DesktopChoice.split(value)
            choice.desktop = read
            if let rest { keep(rest, as: "desktop", "\(id) desktop takes on, size, front and place, such as desktop = { on = true, size = \"wide\" }.") }
        }
        if let value = table["key"] {
            if case .string(let text) = value, let key = ActionKey(text: text) { choice.key = key } else {
                keep(value, as: "key", "\(id) cannot use the key \(value.word).")
            }
        }
        if let value = table["places"] {
            var rest: ConfigDocument.Value? = value
            if case .table(var pairs) = value {
                var cells: [Int: PanelCell] = [:]
                for (name, value) in pairs {
                    guard let columns = Int(name), case .string(let text) = value, let cell = PanelCell(text: text) else { continue }
                    cells[columns] = cell
                    pairs[name] = nil
                }
                choice.cells = cells
                rest = pairs.isEmpty ? nil : .table(pairs)
            }
            if let rest { keep(rest, as: "places", "\(id) places takes a row and a column for each width, such as places = { 4 = \"0 2\" }.") }
        }
        if let value = table["commands"] {
            var rest: ConfigDocument.Value? = value
            if case .table(var pairs) = value {
                var words: [String: String] = [:]
                for (name, value) in pairs {
                    guard case .string(let word) = value else { continue }
                    words[name] = word
                    pairs[name] = nil
                }
                choice.commands = words
                rest = pairs.isEmpty ? nil : .table(pairs)
            }
            if let rest { keep(rest, as: "commands", "\(id) commands takes a word for each command, such as commands = { snooze = \"sz\" }, or \"\" to remove it.") }
        }
        for key in table.keys.sorted() where !ReservedSetting.choiceKeys.union(["id", "size", "key", "places", "commands", "desktop"] + Self.deprecatedChoices).contains(key) {
            if let value = table[key] { keep(value, as: key, "\(key) is not a setting of a spot.") }
        }
        return choice
    }
}
