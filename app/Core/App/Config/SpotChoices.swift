import Foundation

public struct SpotChoices: Equatable, Sendable {
    public struct Choice: Equatable, Sendable {
        public let id: String
        public var size: SpotSize?
        public var isOnPanel: Bool?
        public var isInSearch: Bool?
        public var areItemsInSearch: Bool?
        public var isInMenuBar: Bool?
        public var isOnDesktop: Bool?
        public var desktopPlace: DesktopPlace?
        public var isDesktopFront: Bool?
        public var desktopSize: SpotSize?
        public var key: ActionKey?
        public var cells: [Int: PanelCell]?
        public var commands: [String: String]?

        public init(id: String, size: SpotSize? = nil, isOnPanel: Bool? = nil, isInSearch: Bool? = nil, isInMenuBar: Bool? = nil, key: ActionKey? = nil) {
            self.id = id
            self.size = size
            self.isOnPanel = isOnPanel
            self.isInSearch = isInSearch
            self.isInMenuBar = isInMenuBar
            self.key = key
        }
    }

    public private(set) var choices: [Choice] {
        didSet { places = Self.places(of: choices) }
    }
    private var places: [String: Int]

    public init(choices: [Choice] = []) {
        self.choices = choices
        places = Self.places(of: choices)
    }

    private static func places(of choices: [Choice]) -> [String: Int] {
        Dictionary(choices.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })
    }

    private func choice(of id: String) -> Choice? {
        places[id].map { choices[$0] }
    }

    public func spot(openedBy key: ActionKey, over defaults: SpotChoices) -> String? {
        if let own = choices.first(where: { $0.key == key }) { return own.id }
        return defaults.choices.first { choice in choice.key == key && self.choice(of: choice.id)?.key == nil }?.id
    }

    func key(of id: String, over defaults: SpotChoices = SpotChoices()) -> ActionKey? {
        choice(of: id)?.key ?? defaults.choice(of: id)?.key
    }

    mutating func set(key: ActionKey?, of id: String) {
        change(id) { $0.key = key }
    }

    public func size(of id: String) -> SpotSize? {
        choice(of: id)?.size
    }

    public func isOnPanel(of id: String) -> Bool? {
        choice(of: id)?.isOnPanel
    }

    public func isInSearch(of id: String) -> Bool? {
        choice(of: id)?.isInSearch
    }

    public func isInSearch(of id: String, over defaults: SpotChoices) -> Bool {
        isOn(.search, of: id, over: defaults) == true
    }

    public func cells(of id: String) -> [Int: PanelCell]? {
        choice(of: id)?.cells
    }

    public func commands(of id: String) -> [String: String]? {
        choice(of: id)?.commands
    }

    public var menuBar: Set<String> {
        Set(choices.filter { $0.isInMenuBar == true }.map(\.id))
    }

    public var desktop: Set<String> {
        Set(choices.filter { $0.isOnDesktop == true }.map(\.id))
    }

    public func desktopPlace(of id: String) -> DesktopPlace? {
        choice(of: id)?.desktopPlace
    }

    public func isDesktopFront(of id: String) -> Bool {
        choice(of: id)?.isDesktopFront == true
    }

    public func desktopSize(of id: String) -> SpotSize? {
        choice(of: id)?.desktopSize
    }

    func only(_ id: String) -> SpotChoices {
        SpotChoices(choices: choice(of: id).map { [$0] } ?? [])
    }

    public func names(_ id: String) -> Bool {
        places[id] != nil
    }

    public func ordered(_ spots: [Spot]) -> [Spot] {
        var listed = spots.filter { places[$0.id] != nil }.sorted { places[$0.id]! < places[$1.id]! }.makeIterator()
        return spots.map { places[$0.id] != nil ? listed.next()! : $0 }
    }

    mutating func forget(where isGone: (String) -> Bool) {
        choices.removeAll { isGone($0.id) }
    }

    mutating func rename(_ old: String, to new: String) {
        choices = choices.map { choice in
            guard choice.id == old else { return choice }
            var renamed = Choice(id: new, size: choice.size, isOnPanel: choice.isOnPanel, isInSearch: choice.isInSearch, isInMenuBar: choice.isInMenuBar, key: choice.key)
            renamed.areItemsInSearch = choice.areItemsInSearch
            renamed.isOnDesktop = choice.isOnDesktop
            renamed.desktopPlace = choice.desktopPlace
            renamed.isDesktopFront = choice.isDesktopFront
            renamed.desktopSize = choice.desktopSize
            renamed.cells = choice.cells
            renamed.commands = choice.commands
            return renamed
        }
    }

    mutating func name(_ ids: [String]) {
        choices += ids.filter { places[$0] == nil }.map { Choice(id: $0) }
    }

    public mutating func arrange(_ ids: [String]) {
        let listed = Set(ids)
        let kept = choices.filter { !listed.contains($0.id) }
        choices = ids.map { id in choice(of: id) ?? Choice(id: id) } + kept
    }

    public mutating func set(size: SpotSize, of id: String) {
        change(id) { $0.size = size }
    }

    public mutating func set(isOnPanel: Bool, of id: String) {
        change(id) { $0.isOnPanel = isOnPanel }
    }

    public mutating func set(cell: PanelCell?, of id: String, columns: Int) {
        change(id) { choice in
            var cells = choice.cells ?? [:]
            cells[columns] = cell
            choice.cells = cells.isEmpty ? nil : cells
        }
    }

    public mutating func set(desktopPlace: DesktopPlace, of id: String) {
        change(id) { $0.desktopPlace = desktopPlace }
    }

    public mutating func set(desktopSize: SpotSize, of id: String) {
        change(id) { $0.desktopSize = desktopSize }
    }

    public mutating func set(isDesktopFront: Bool, of id: String) {
        change(id) { $0.isDesktopFront = isDesktopFront ? true : nil }
    }

    mutating func forgetDesktopPlaces() {
        for index in choices.indices { choices[index].desktopPlace = nil }
    }

    public mutating func set(isInSearch: Bool, of id: String) {
        change(id) { $0.isInSearch = isInSearch }
    }

    public mutating func set(isInMenuBar: Bool, of id: String) {
        change(id) { $0.isInMenuBar = isInMenuBar }
    }

    public func isOn(_ place: SpotPlace, of id: String, over defaults: SpotChoices) -> Bool? {
        guard place != .panel, let key = Self.key(of: place) else { return nil }
        let chosen = choice(of: id)?[keyPath: key] ?? defaults.choice(of: id)?[keyPath: key]
        return [.search, .searchItems].contains(place) ? chosen != false : chosen == true
    }

    public mutating func set(_ place: SpotPlace, isOn: Bool, of id: String) {
        guard let key = Self.key(of: place) else { return }
        change(id) { $0[keyPath: key] = isOn }
    }

    private static func key(of place: SpotPlace) -> WritableKeyPath<Choice, Bool?>? {
        switch place {
        case .panel: \.isOnPanel
        case .desktop: \.isOnDesktop
        case .search: \.isInSearch
        case .searchItems: \.areItemsInSearch
        case .menuBar: \.isInMenuBar
        case .attachment, .menu, .float: nil
        }
    }

    static var switches: [(key: String, field: WritableKeyPath<Choice, Bool?>)] {
        [("panel", \.isOnPanel), ("search", \.isInSearch), ("search-items", \.areItemsInSearch), ("tray", \.isInMenuBar), ("desktop", \.isOnDesktop)]
    }

    private mutating func change(_ id: String, _ work: (inout Choice) -> Void) {
        if places[id] == nil { choices.append(Choice(id: id)) }
        choices.indices.filter { choices[$0].id == id }.forEach { work(&choices[$0]) }
    }

    var tables: [ConfigDocument.Table] {
        choices.map { choice in
            ConfigDocument.Table("spots", [
                ("id", .string(choice.id)),
                ("size", (choice.size?.name).map { .string($0) })
            ] + Self.switches.map { ($0.key, choice[keyPath: $0.field].map { .boolean($0) }) } + [
                ("desktop-place", (choice.desktopPlace?.text).map { .string($0) }),
                ("desktop-size", (choice.desktopSize?.name).map { .string($0) }),
                ("desktop-front", choice.isDesktopFront.map { .boolean($0) }),
                ("key", (choice.key?.text).map { .string($0) }),
                ("places", choice.cells.map { cells in .table(Dictionary(uniqueKeysWithValues: cells.map { (String($0.key), .string("\($0.value.row) \($0.value.column)")) })) }),
                ("commands", choice.commands.map { .table($0.mapValues { .string($0) }) })
            ])
        }
    }
}
