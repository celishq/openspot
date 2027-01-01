public struct CommandAction: Equatable, Sendable {
    public enum Scope: String, Sendable {
        case item
        case spot
    }

    public enum Kind: Equatable, Sendable {
        case frame(String)
        case command(String)
        case word(String)
        case history
        case peek
        case act(BlockAct, name: String)
        case group(String)
        case playback
        case sort(String)
        case open
        case hide
        case alias
        case secret(String)
        case option(String)
        case take(spot: String, action: String)
        case fix
        case settings
        case showInStore
        case reset
    }

    public static let history = history(titled: "Timeline")

    public static func history(titled title: String) -> CommandAction {
        CommandAction(kind: .history, title: title, key: ActionKey(text: "cmd+y"), scope: .spot, after: .stay)
    }


    public static let peek = CommandAction(kind: .peek, title: "Peek", key: ActionKey(text: "cmd+p"), scope: .item, after: .stay)

    public static let playback = CommandAction(kind: .playback, title: "Pause", scope: .item, after: .stay)

    static func playback(isPlaying: Bool) -> CommandAction {
        CommandAction(kind: .playback, title: isPlaying ? "Pause" : "Play", scope: .item, after: .stay)
    }

    static func act(_ act: BlockAct, name: String, title: String) -> CommandAction {
        CommandAction(kind: .act(act, name: name), title: title, scope: .item, after: AfterPress(close: nil, act: act))
    }

    static func sorts(_ columns: ListColumns) -> [CommandAction] {
        let sorts = columns.all.map { column in
            let arrow = columns.sort.flatMap { $0.key == column.key ? " " + $0.arrow : nil } ?? ""
            return CommandAction(kind: .sort(column.key), title: column.title + arrow, scope: .spot, after: .stay)
        }
        return [group(sortGroup, title: "Sort By")] + sorts
    }

    private static let sortGroup = "sort"

    static func group(_ name: String, title: String) -> CommandAction {
        CommandAction(kind: .group(name), title: title, scope: .item, after: .stay)
    }

    public static let open = CommandAction(kind: .open, title: "Open", scope: .spot, after: .stay)

    public static let hide = CommandAction(kind: .hide, title: "Hide from Search", scope: .item, after: .stay)

    static let alias = CommandAction(kind: .alias, title: "Set Alias…", scope: .item, after: .stay)

    public static func command(_ offer: Manifest.Action) -> CommandAction {
        CommandAction(kind: .command(offer.id), title: offer.title ?? "", scope: .spot, of: offer)
    }

    public static func word(_ name: String, shown word: String? = nil) -> CommandAction {
        CommandAction(kind: .word(name), title: word ?? name, scope: .spot, after: .close)
    }

    static func take(_ action: TakingAction, by spot: String) -> CommandAction {
        CommandAction(kind: .take(spot: spot, action: action.name), title: action.title, key: action.key, scope: .item, of: action.source)
    }

    static let settings = CommandAction(kind: .settings, title: "Settings", key: ActionKey(name: ",", isCommand: true), scope: .spot, after: .stay)

    static let showInStore = CommandAction(kind: .showInStore, title: "Show in Store", scope: .spot, after: .stay)

    static let reset = CommandAction(kind: .reset, title: "Reset to Defaults", scope: .spot, after: .stay)

    static func fix(_ title: String) -> CommandAction {
        CommandAction(kind: .fix, title: title, scope: .item, after: .stay)
    }

    static func secret(_ key: String, title: String) -> CommandAction {
        CommandAction(kind: .secret(key), title: "Change \(title)", scope: .spot, after: .stay)
    }

    static func option(_ key: String, title: String) -> CommandAction {
        CommandAction(kind: .option(key), title: "Change \(title)", scope: .spot, after: .stay)
    }

    public let kind: Kind
    public let title: String
    public let key: ActionKey?
    public let scope: Scope
    public let after: AfterPress
    public let confirm: String?
    public let placeholder: String?
    public let wait: String?
    public let isDestructive: Bool
    private var call: String?
    private(set) var carried: [TextBlock.Field] = []
    private(set) var next: [CommandAction] = []

    public init(
        id: String,
        title: String,
        key: ActionKey? = nil,
        scope: Scope = .item,
        after: AfterPress = .stay,
        confirm: String? = nil,
        placeholder: String? = nil,
        wait: String? = nil,
        isDestructive: Bool = false
    ) {
        self.init(kind: .frame(id), title: title, key: key, scope: scope, after: after, confirm: confirm, placeholder: placeholder, wait: wait, isDestructive: isDestructive)
    }

    init(kind: Kind, title: String, key: ActionKey? = nil, scope: Scope, of action: Manifest.Action) {
        self.init(kind: kind, title: title, key: key, scope: scope, after: action.after, confirm: action.confirm, wait: action.wait, isDestructive: action.isDestructive)
    }

    private init(
        kind: Kind,
        title: String,
        key: ActionKey? = nil,
        scope: Scope = .item,
        after: AfterPress = .stay,
        confirm: String? = nil,
        placeholder: String? = nil,
        wait: String? = nil,
        isDestructive: Bool = false
    ) {
        self.kind = kind
        self.title = title
        self.key = key
        self.scope = scope
        self.after = after
        self.confirm = confirm
        self.placeholder = placeholder
        self.wait = wait
        self.isDestructive = isDestructive
    }

    var section: MenuSection {
        switch kind {
        case .settings, .alias: .change
        case .hide: .away
        default: .use
        }
    }

    public var ownID: String? {
        switch kind {
        case .frame(let id), .command(let id): id
        default: nil
        }
    }

    public var id: String {
        switch kind {
        case .frame(let id): id
        case .command(let id): "openspot.command." + id
        case .word(let name): "openspot.word." + name
        case .history: "openspot.history"
        case .peek: "openspot.peek"
        case .act(_, let name), .group(let name): "openspot.act." + name
        case .playback: "openspot.playback"
        case .sort(let key): "openspot.act.\(Self.sortGroup)." + key
        case .open: "openspot.open"
        case .hide: "openspot.hide"
        case .alias: "openspot.alias"
        case .secret(let key): "openspot.secret." + key
        case .option(let key): "openspot.option." + key
        case .take(let spot, let action): "openspot.take." + spot + "/" + action
        case .fix: "openspot.fix"
        case .settings: "openspot.settings"
        case .showInStore: "openspot.store"
        case .reset: "openspot.reset"
        }
    }

    func giving(_ value: String, as input: String) -> CommandAction {
        var action = self
        action.carried.append(TextBlock.Field(key: input, value: value))
        return action
    }

    func acting(on rows: [SpotItem]) -> CommandAction {
        guard ownID != nil else { return self }
        var action = rows.reduce(self) { $0.giving($1.run, as: SpotRun.itemsInput) }
        action.next = next.map { $0.acting(on: rows) }
        return action
    }

    func then(_ next: [CommandAction]) -> CommandAction {
        var action = self
        action.next = next
        return action
    }

    var carriedRows: [TextBlock.Field] {
        carried.filter { $0.key == SpotRun.itemsInput }
    }

    public var callName: String {
        if let call { call } else if case .command(let id) = kind { id } else { id }
    }

    public init?(id: String, block: TextBlock) {
        guard let title = block.value("title") else { return nil }
        var key: ActionKey?
        if let name = block.value("shortcut") {
            guard let parsed = ActionKey(text: name) else { return nil }
            key = parsed
        }
        guard let scope = Scope(rawValue: block.value("scope") ?? Scope.item.rawValue) else { return nil }
        self.init(
            id: id,
            title: title,
            key: key,
            scope: scope,
            after: AfterPress(close: block.flag("close")),
            confirm: block.value("confirm"),
            placeholder: block.value("placeholder"),
            wait: block.value("wait"),
            isDestructive: block.flag(Manifest.Action.destructiveKey) ?? false
        )
        carried = block.carried
        switch BlockAct(block: block) {
        case .handler(let word)?: call = word
        case let act?: self = .act(act, name: id, title: title)
        case nil: break
        }
    }
}
