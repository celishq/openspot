import Foundation

@dynamicMemberLookup
public struct Spot: Equatable, Sendable {
    @usableFromInline
    final class Header: Sendable {
        @usableFromInline let facts: SpotFacts
        let takingActions: [TakingAction]
        let drops: [TakingAction]
        let needs: [AccessNeed]

        init(_ facts: SpotFacts) {
            self.facts = facts
            needs = AccessNeed.list(own: facts.ownUses, actions: facts.actionUses, reasons: facts.reasons)
            takingActions = facts.actions.filter { $0.title != nil }.compactMap { TakingAction($0, of: facts.name) }
            drops = facts.actions.filter { $0.files != nil }.compactMap { TakingAction($0, of: facts.name) }
        }
    }

    @usableFromInline private(set) var header: Header

    public var needs: [AccessNeed] {
        header.needs
    }
    public private(set) var kind: SpotKind
    public private(set) var pick: AfterPress
    public private(set) var keepsRecent = true
    public private(set) var newActionID: String?
    public private(set) var shape = CardShape()
    public internal(set) var isAdded = false
    public private(set) var openTitle: String?
    public private(set) var frameActions: [CommandAction]
    public private(set) var rows: SpotRows?
    private var chosenIcon: Icon?

    public init(
        id: String,
        name: String,
        url: URL,
        kind: SpotKind = .launch,
        size: SpotSize = .wide,
        symbol: String = "app",
        icon: Icon? = nil,
        subtitle: String? = nil,
        triggers: Manifest.Triggers = Manifest.Triggers(),
        pick: AfterPress = .close,
        isFound: Bool = true,
        order: Int = 0,
        openTitle: String? = nil,
        frameActions: [CommandAction] = [],
        host: HostSheet? = nil,
        growsFromField: Bool = false,
        mode: SpotMode = .once,
        dataName: String? = nil,
        isOnPanel: Bool = true,
        commands: [Manifest.Action] = [],
        offeredActions: [OfferedAction] = [],
        settings: [Manifest.Setting] = [],
        views: [String: String] = [:],
        viewDates: [String: Date] = [:],
        uses: Set<SpotUse> = [],
        ownUses: Set<SpotUse>? = nil,
        keywords: [String] = [],
        editsSpots: Bool = false,
        starts: SpotStart? = nil
    ) {
        let isAttachmentSource = uses.contains(.attachment)
        let isCard = Self.isCard(uses: uses, triggers: triggers)
        header = Header(SpotFacts(
            id: id, name: name, url: url, size: size, headerIcon: icon, baseSymbol: symbol, subtitle: subtitle,
            hasSheet: triggers.shows || !triggers.search && commands.isEmpty && offeredActions.isEmpty,
            isFound: isFound && isCard, isAttachmentSource: isAttachmentSource, order: order,
            host: host, growsFromField: growsFromField, mode: mode,
            dataName: dataName, isOnPanel: isOnPanel && isCard, views: views, viewDates: viewDates, uses: uses, ownUses: ownUses ?? uses,
            commands: commands, offeredActions: offeredActions, triggers: triggers, settings: settings, keywords: keywords,
            editsSpots: editsSpots, starts: starts
        ))
        self.kind = kind
        self.pick = pick
        self.openTitle = openTitle
        self.frameActions = frameActions
    }

    @inlinable
    public subscript<Value>(dynamicMember path: KeyPath<SpotFacts, Value>) -> Value {
        header.facts[keyPath: path]
    }

    public subscript<Value>(dynamicMember path: WritableKeyPath<SpotFacts, Value>) -> Value {
        get { header.facts[keyPath: path] }
        set {
            var facts = header.facts
            facts[keyPath: path] = newValue
            header = Header(facts)
        }
    }

    public static func == (left: Spot, right: Spot) -> Bool {
        (left.header === right.header || left.header.facts == right.header.facts) && left.kind == right.kind && left.pick == right.pick
            && left.keepsRecent == right.keepsRecent && left.newActionID == right.newActionID && left.openTitle == right.openTitle
            && left.frameActions == right.frameActions && left.rows == right.rows
            && left.chosenIcon == right.chosenIcon && left.isAdded == right.isAdded
    }

    public var icon: Icon? {
        chosenIcon ?? header.facts.headerIcon
    }

    public var picture: String {
        self.image ?? self.file ?? self.glyph ?? self.symbol
    }

    public func comesBefore(_ other: Spot) -> Bool {
        self.name.localizedStandardCompare(other.name) == .orderedAscending
    }

    public var symbol: String {
        icon?.symbol ?? header.facts.baseSymbol
    }

    public var headerSymbol: String? {
        icon?.symbol
    }

    public var image: String? {
        icon?.image
    }

    public var file: String? {
        icon?.file
    }

    public var glyph: String? {
        icon?.glyph
    }

    public var pictureIcon: Icon? {
        icon.flatMap { $0.isPicture ? $0 : nil }
    }

    public var reachesAccountKey: Bool {
        SpotUse.reachesAccountKey(self.uses, isBuiltIn: self.isBuiltIn)
    }

    func fence(in settings: [String: [String: String]], given message: Message? = nil) -> Sandbox? {
        guard !SpotUse.runsOutsideTheSandbox(self.uses) else { return nil }
        let reach = SpotReach(spot: self, settings: settings)
        let opening = self.listed[.browser] == nil ? self.uses : self.uses.subtracting([.browser])
        var sandbox = Sandbox(uses: opening, folders: folders(in: settings))
        sandbox.reads = [folder.path] + (message.map(given) ?? [])
        sandbox.sites = reach.sites
        return sandbox
    }

    func folders(in settings: [String: [String: String]]) -> [String]? {
        let picks = picks(in: settings)
        return writes(in: settings).map { $0 + picks } ?? (picks.isEmpty ? nil : picks)
    }

    func siteRefusal(_ host: String) -> String? {
        guard let sites = SpotReach(spot: self).sites, !SiteProxy.allows(host, in: sites) else { return nil }
        return "Openspot keeps \(self.name) from reaching \(host). Add it to [uses.network] in its spot.toml."
    }

    func pageRefusal(_ address: String) -> String? {
        guard let sites = self.listed[.browser]?.keys.sorted() else { return nil }
        let url = URL(string: address)
        let isPlain = !address.contains { $0 == "\\" || $0.isWhitespace } && url?.user() == nil && ["http", "https"].contains(url?.scheme?.lowercased() ?? "")
        if isPlain, let host = url?.host(), SiteProxy.allows(host, in: sites) { return nil }
        return "Openspot keeps \(self.name) from opening \(address). Add its site to [uses.browser] in its spot.toml."
    }

    func picks(in settings: [String: [String: String]]) -> [String] {
        self.settings.filter { $0.parameter.type.kind == .file && !$0.writes }.flatMap { field in
            Self.paths(in: settings[self.id]?[field.id] ?? field.defaultValue ?? "")
        }
    }

    func given(in message: Message) -> [String] {
        let kinds: Set<ValueType.Kind> = [.file, .attachment]
        let inputs = Set((self.actions.first { $0.id == message.handler }?.inputs ?? []).filter { kinds.contains($0.type.kind) }.map(\.name))
        return message.inputs.filter { inputs.contains($0.key) || $0.key.hasPrefix("openspot.attachment") }.flatMap { Self.paths(in: $0.value) }
    }

    private static func paths(in value: String) -> [String] {
        value.split(separator: "\n").map(String.init).filter { $0.hasPrefix("/") }
    }

    func writes(in settings: [String: [String: String]]) -> [String]? {
        guard let field = self.settings.first(where: \.writes) else { return nil }
        return (settings[self.id]?[field.id] ?? field.defaultValue ?? "").split(separator: "\n").map(String.init).filter { $0.hasPrefix("/") || $0 == Sandbox.home }
    }

    public var fault: FaultSpot? {
        if case .fault(let fault)? = self.host { fault } else { nil }
    }

    public func action(_ id: String) throws -> Manifest.Action {
        if let action = self.actions.first(where: { $0.id == id }) { return action }
        let names = self.actions.map(\.id)
        throw SpotError.fault("\(self.name) has no action \(id). " + (names.isEmpty ? "It declares no [actions]." : "Name one of its [actions]: \(names.joined(separator: ", "))."))
    }

    func timeout(of handler: String) -> TimeInterval? {
        self.actions.first { $0.id == handler }?.timeout
    }

    func waits(on handler: String) -> Bool {
        timeout(of: handler) != nil
    }

    public func icon(of command: String) -> Icon {
        Icon(text: self.commands.first { $0.id == command }?.icon) ?? .symbol(self.symbol)
    }

    public var opensToKeys: Bool {
        self.host == nil && !self.hasSheet && !self.commands.isEmpty
    }

    public var mainCommand: String? {
        guard self.host == nil, let first = self.commands.first else { return nil }
        return !self.hasSheet || self.commands.count == 1 && first.after == .close ? first.id : nil
    }

    public var mainAct: MainAct {
        switch kind {
        case .toggle: .toggle
        case .slider: MainAct.none
        case .launch, .list: mainCommand.map(MainAct.command) ?? .sheet
        }
    }

    public var opensOnReturn: Bool {
        mainAct == .sheet
    }

    public var keepsHistory: Bool {
        mainCommand != nil && self.hasSheet
    }

    private var settingKeys: [SpotRows.Key] {
        let icon = picture
        let commands = self.commands.filter { !$0.changes }.map { action in
            SpotRows.Key(act: .command(action.id), title: action.title ?? "", icon: action.icon ?? icon, isChangeable: isChangeable(action.id), takesTurns: action.takesTurns)
        }
        let float = offers(.float) ? [SpotRows.Key(act: .float, title: self.floatsAtTextCursor ? "Float at the text cursor" : SpotPlace.float.title, icon: SpotPlace.float.icon)] : []
        return [SpotRows.Key(act: .open, title: "Open", icon: icon)] + commands + float
    }

    func takingRows(defaults: SpotChoices) -> Spot {
        guard self.host == nil else { return self }
        var spot = self
        spot.rows = SpotRows(
            spot: self.id,
            fields: self.settings,
            tiles: SpotPlace.tiles.filter { $0.control == .toggle && offers($0) },
            keys: settingKeys,
            defaults: defaults,
            name: self.name,
            chosen: Set(self.actions.map(\.id)),
            shipsOff: self.isBuiltIn ? nil : self.shipsOff,
            takesAlias: self.isFound
        )
        return spot
    }

    public func editSheet(of owner: Spot, isOwn: Bool) -> Spot? {
        guard self.editsSpots, self.isBuiltIn else { return nil }
        var spot = Spot(
            id: OwnedSheet.edit.id(of: owner.id),
            name: "Edit \(owner.fault?.name ?? owner.name)",
            url: self.url,
            kind: .list,
            size: owner.size,
            symbol: owner.header.facts.baseSymbol,
            icon: owner.icon,
            triggers: self.triggers.showing,
            isFound: false,
            mode: self.mode,
            dataName: self.dataName,
            isOnPanel: false,
            uses: self.uses
        )
        spot.isBuiltIn = true
        spot.editedFile = owner.url
        spot.events = self.events
        spot.bindings = self.bindings
        return spot
    }

    func added(at date: Date) -> Spot {
        var spot = self
        spot.order = -Int(date.timeIntervalSince1970)
        return spot
    }

    func installed(at date: Date) -> Spot {
        var spot = self
        spot.installDate = date
        return spot
    }

    func withIcon(_ text: String?) -> Spot {
        guard let icon = Icon(text: text) else { return self }
        var spot = self
        spot.chosenIcon = icon
        return spot
    }

    func hidingAttachment(_ isHidden: Bool) -> Spot {
        guard isHidden, self.isAttachmentSource else { return self }
        var spot = self
        spot.isAttachmentHidden = true
        return spot
    }

    func isOn(by setting: String?) -> Bool {
        setting.flatMap(Bool.init) ?? !self.shipsOff
    }

    func turning(_ setting: String?) -> Spot {
        let isOff = !isOn(by: setting)
        guard self.host == nil, !self.isBuiltIn, isOff != self.isOff else { return self }
        var spot = self
        spot.isOff = isOff
        return spot
    }

    func hidingMenu(_ isHidden: Bool) -> Spot {
        guard isHidden, offers(.menu) else { return self }
        var spot = self
        spot.isMenuHidden = true
        return spot
    }

    func builtIn() -> Spot {
        var spot = self
        spot.isBuiltIn = true
        return spot
    }

    public var folder: URL {
        self.url.deletingLastPathComponent()
    }

    public var headerState: SpotState {
        SpotState(title: self.name, subtitle: self.subtitle, isOnPanel: self.isOnPanel)
    }

    public var showsState: Bool {
        (self.triggers.showsOnPanel || self.showsAtLaunch) && !self.showsRowsInSearch && !self.mode.stays
    }

    public var showsRowsInSearch: Bool {
        self.places.contains(.search)
    }

    public var answersSearch: Bool {
        self.triggers.search
    }

    public var joinsSearch: Bool {
        self.showsRowsInSearch || self.answersSearch
    }

    public var showsAtLaunch: Bool {
        self.triggers.events.contains(EventName.appLaunch)
    }

    public var lendsSearchRows: Bool {
        self.showsRowsInSearch && !self.triggers.showsOnPanel && self.triggers.every == nil
    }

    public var showsInSheet: Bool {
        self.triggers.opensSheet || self.lendsSearchRows
    }

    public var takesHandlers: Bool {
        self.host == nil
    }

    public func offers(_ place: SpotPlace) -> Bool {
        guard self.host == nil else { return false }
        switch place.source {
        case .manifest: return place == .search ? self.joinsSearch || self.isFound : self.places.contains(place)
        case .items: return self.showsRowsInSearch
        case .uses: return self.isAttachmentSource
        case .offers: return !self.isBuiltIn && !(header.takingActions.isEmpty && self.offeredActions.isEmpty)
        case .sheet: return self.hasSheet
        }
    }

    public var takesFiles: Bool {
        header.drops.contains { $0.drop?.files == true }
    }

    public var takesFolders: Bool {
        header.drops.contains { $0.drop?.takesFolders == true }
    }

    public var takesDrops: Bool {
        !header.drops.isEmpty
    }

    public func runsOnOpen(over front: String?, feedsAttachment: Bool) -> Bool {
        self.triggers.opens(over: front) && (!self.isAttachmentSource || feedsAttachment && !self.isAttachmentHidden)
    }

    public var isCard: Bool {
        Self.isCard(uses: self.uses, triggers: self.triggers)
    }

    static func isCard(uses: Set<SpotUse>, triggers: Manifest.Triggers) -> Bool {
        !uses.contains(.attachment) || triggers.opensSheet
    }

    public func takes(_ value: Thing) -> Bool {
        header.drops.contains { $0.fits(value) }
    }

    func dropActions(_ value: Thing) -> [TakingAction] {
        header.drops.filter { $0.fits(value) }
    }

    var takingActions: [TakingAction] {
        self.isMenuHidden ? [] : header.takingActions
    }

    public var attachmentIcon: Icon? {
        pictureIcon ?? (symbol.isEmpty ? nil : .symbol(symbol))
    }

    func offers(_ value: Thing) -> Bool {
        self.takingActions.contains { $0.fits(value) }
    }

    public var newAction: CommandAction? {
        newActionID.flatMap { id in frameActions.first { $0.id == id } ?? self.commands.first { $0.id == id }.map(CommandAction.command) }
    }

    var makingAction: CommandAction? {
        newAction.flatMap { (try? action($0.callName))?.textInput != nil ? $0 : nil }
    }

    public func taking(_ output: Frame, shape: CardShape? = nil) -> Spot {
        var command = self
        command.frameActions = output.actions
        command.openTitle = output.openTitle
        command.pick = output.pick
        command.keepsRecent = output.keepsRecent
        command.newActionID = output.newActionID
        command.shape = shape ?? output.shape
        if showsState { command.kind = output.kind }
        return command
    }

    public func state(of output: Frame) throws -> SpotState {
        guard showsState else { return headerState }
        guard output.root != nil || output.errors.isEmpty else { throw SpotError.badState }
        let state = SpotState(output: output, header: headerState).leading(with: icon ?? .symbol(symbol))
        guard self.isBuiltIn, let isOnPanel = output.root?.flag(RootKey.shown) else { return state }
        return state.onPanel(isOnPanel)
    }

    public func frameActions(for item: SpotItem?) -> [CommandAction] {
        frameActions.filter { ($0.scope == .spot || item != nil) && item?.hides?.contains($0.id) != true }
    }

    public func openTitle(hasItem: Bool) -> String? {
        if hasItem { return openTitle ?? "Open" }
        switch mainAct {
        case .toggle: return "Toggle"
        case .command(let command): return self.commands.first { $0.id == command }?.title ?? "Open"
        case .sheet: return "Open"
        case .none: return nil
        }
    }


}
