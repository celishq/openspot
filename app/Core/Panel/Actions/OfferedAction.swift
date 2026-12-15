import Foundation

public struct OfferedAction: Equatable, Sendable {
    public let action: CommandAction
    public let owner: String
    public private(set) var group: String?
    public let origins: Set<SpotOrigin>
    public let isOffPanelOnly: Bool
    public let isOnPanelOnly: Bool
    public let isRunningOnly: Bool
    public let when: String?
    public let isSearchOnly: Bool
    private let ownPlace: MenuGroup

    var place: MenuGroup {
        group == nil ? ownPlace : .spots
    }

    static let place = "actions"

    static let originWords: [String: SpotOrigin] = ["mine": .mine, "core": .core, "builtin": .builtIn]
    static let offPanelWord = "off-panel"
    static let onPanelWord = "on-panel"
    static let runningWord = "running"
    static let searchWord = "search"
    private static let filters: Set<String> = [offPanelWord, onPanelWord, runningWord, searchWord]

    public init(action: CommandAction, owner: String = "", group: String? = nil, origins: Set<SpotOrigin> = [], isOffPanelOnly: Bool = false, isOnPanelOnly: Bool = false, isRunningOnly: Bool = false, isSearchOnly: Bool = false, place: MenuGroup = .change, when: String? = nil) {
        self.action = action
        self.owner = owner
        self.group = group
        self.origins = origins
        self.isOffPanelOnly = isOffPanelOnly
        self.isOnPanelOnly = isOnPanelOnly
        self.isRunningOnly = isRunningOnly
        self.isSearchOnly = isSearchOnly
        ownPlace = place
        self.when = when
    }

    static func read(_ commands: [Manifest.Action], owner: String, of name: String, isInline: Bool, isApp: Bool = true) throws -> [OfferedAction] {
        let isOther = { (line: String) in line.split(separator: " ").first.map(String.init) != place }
        if let command = commands.first(where: { $0.offers.contains(where: isOther) }) {
            let word = command.offers.first(where: isOther) ?? ""
            throw SpotError.fault("\(name) has offers = [\"\(word)\"] in \(command.section). A command offers only offers = [\"actions\"]")
        }
        var offered: [OfferedAction] = []
        for command in commands {
            let parent = command.id.lastIndex(of: ".").flatMap { dot in offered.first { $0.action.id == String(command.id[..<dot]) } }
            let line = command.offers.first
            guard line != nil || parent != nil else { continue }
            let key = command.shortcut.map { ActionKey(text: $0) }
            guard let title = command.title, !title.isEmpty, key != .some(nil) else {
                throw SpotError.fault("\(name) cannot read \(command.section). Give it an ID with no space and a title, such as [actions.change] with title = \"Change Icon\"")
            }
            if let parent, line != nil {
                throw SpotError.fault("\(name) offers \(command.section), which shows in the submenu of \(parent.action.id) and takes its place. Remove its offers")
            }
            let when = try Self.when(of: command, name: name, isInline: isInline)
            let menuAction = CommandAction(
                id: command.id, title: title, key: key ?? nil, scope: .spot, after: command.after,
                confirm: command.confirm
            )
            let words = Self.words(String((line ?? place).dropFirst(place.count)))
            let origins = try parent?.origins ?? Self.origins(words.filter { !filters.contains($0) && !(isApp && MenuGroup.words[$0] != nil) }, of: name)
            let isOffPanelOnly = parent?.isOffPanelOnly ?? words.contains(offPanelWord)
            let isOnPanelOnly = parent?.isOnPanelOnly ?? words.contains(onPanelWord)
            let isRunningOnly = parent?.isRunningOnly ?? words.contains(runningWord)
            let isSearchOnly = parent?.isSearchOnly ?? words.contains(searchWord)
            let place = parent?.ownPlace ?? words.lazy.compactMap { MenuGroup.words[$0] }.first ?? .change
            offered.append(OfferedAction(action: menuAction, owner: owner, group: name, origins: origins, isOffPanelOnly: isOffPanelOnly, isOnPanelOnly: isOnPanelOnly, isRunningOnly: isRunningOnly, isSearchOnly: isSearchOnly, place: place, when: when))
        }
        return offered
    }

    private static func when(of command: Manifest.Action, name: String, isInline: Bool) throws -> String? {
        guard let handler = command.when else { return nil }
        guard isInline else {
            throw SpotError.fault("\(name) has when = \"\(handler)\" in \(command.section), which only a JavaScript spot can answer. Remove it, or write the spot as a .js file")
        }
        guard handler.range(of: "^[A-Za-z_$][A-Za-z0-9_$]*$", options: .regularExpression) != nil else {
            throw SpotError.fault("\(name) has when = \"\(handler)\" in \(command.section). Name a handler of the spot, such as when = \"hasIcon\"")
        }
        return handler
    }

    private static func words(_ filter: String) -> [String] {
        filter.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private static func origins(_ words: [String], of name: String) throws -> Set<SpotOrigin> {
        try Set(words.map { word in
            guard let origin = originWords[word] else {
                throw SpotError.fault("\(name) offers actions to an unknown card: \(word). Use mine, core, builtin, on-panel, off-panel, running or search")
            }
            return origin
        })
    }

    func ofTheApp() -> OfferedAction {
        var offered = self
        offered.group = nil
        return offered
    }

    public func fits(_ origin: SpotOrigin) -> Bool {
        origins.isEmpty || origins.contains(origin)
    }
}
