import Foundation

extension SpotsModel {
    public struct Entry: Identifiable, Equatable {
        public enum Role: Sendable {
            case card
            case item
            case answer
            case command
            case action
            case fix
        }

        public enum Glyph: Equatable, Sendable {
            case working(Icon)
            case picture
            case symbol(String)
        }

        public let id: String
        public let item: SpotItem?
        public let role: Role
        private let sizeChoice: SpotSize?
        private let defaultSize: SpotSize?
        private let run: SpotRun?
        private let fixedSpot: Spot
        private let fixedState: SpotState
        private let panelChoice: Bool?
        private let isInSearch: Bool
        private let wordChoices: [String: String]
        public let cells: [Int: PanelCell]

        public init(spot: Spot, run: SpotRun?, choice: SpotChoices = SpotChoices(), defaults: SpotChoices = SpotChoices(), isCore: Bool = false, isOwn: Bool = false) {
            id = spot.id
            sizeChoice = choice.size(of: spot.id)
            defaultSize = defaults.size(of: spot.id)
            let isUnplacedCore = isCore && !choice.namesCard(of: spot.id)
            let byDefault = isUnplacedCore ? defaults.isOnPanel(of: spot.id) == true : defaults.isOnPanel(of: spot.id)
            panelChoice = choice.isOnPanel(of: spot.id) ?? byDefault ?? (isOwn ? false : nil)
            isInSearch = choice.isInSearch(of: spot.id, over: defaults)
            wordChoices = choice.commands(of: spot.id) ?? defaults.commands(of: spot.id) ?? [:]
            cells = choice.cells(of: spot.id) ?? defaults.cells(of: spot.id) ?? [:]
            item = nil
            role = .card
            self.run = run
            fixedSpot = spot
            fixedState = spot.headerState
        }

        public init(spot: Spot, item: SpotItem, role: Role = .item, detail: String? = nil) {
            id = "\(spot.id)\n\(item.run)"
            sizeChoice = item.card?.face.answerSize ?? .strip
            defaultSize = nil
            panelChoice = nil
            isInSearch = true
            wordChoices = [:]
            cells = [:]
            self.item = item
            self.role = role
            run = nil
            fixedSpot = spot
            fixedState = item.card ?? SpotState(title: item.title, subtitle: role == .action ? detail : detail ?? (role == .answer ? item.subtitle ?? spot.name : item.path(in: spot)))
        }

        @MainActor public var commandWords: [(name: String, word: String)] {
            spot.triggers.commands.compactMap { name in
                let word = wordChoices[name] ?? name
                return word.isEmpty ? nil : (name, word)
            }
        }

        @MainActor public var spot: Spot {
            run?.spot ?? fixedSpot
        }

        public func cell(in panel: PanelLayout) -> PanelCell? {
            cells[panel.columns]
        }

        @MainActor public var size: SpotSize {
            item == nil ? spot.shape.shaping(ownSize) : ownSize
        }

        @MainActor var isEmpty: Bool {
            item == nil && spot.shape.isEmpty
        }

        @MainActor func panelSpot(in panel: PanelLayout) -> PanelSpot {
            PanelSpot(size: ownSize, cell: cell(in: panel), rows: isEmpty ? 0 : size.rows)
        }

        @MainActor public var ownSize: SpotSize {
            guard item == nil else { return sizeChoice ?? spot.size }
            let size = [sizeChoice, defaultSize].lazy.compactMap(\.self).first(where: spot.sizes.contains) ?? spot.size
            return spot.fault != nil && size == .small ? .wide : size
        }

        @MainActor public var failure: String? {
            run?.failure
        }

        @MainActor public var isFound: Bool {
            isInSearch && spot.isFound
        }

        @MainActor public var wantsPanel: Bool {
            spot.places.contains(.panel) && (panelChoice ?? state.isOnPanel)
        }

        @MainActor public var canLeavePanel: Bool {
            item == nil && spot.host == nil && spot.fault == nil
        }

        @MainActor public var kind: SpotKind {
            item == nil ? spot.kind : .launch
        }

        @MainActor public var symbol: String {
            item?.symbol ?? spot.symbol
        }

        @MainActor public var glyph: Glyph {
            if let icon = act?.status?.icon { return .working(icon) }
            if item?.symbol == nil, spot.pictureIcon != nil || spot.glyph != nil { return .picture }
            return .symbol(symbol)
        }

        @MainActor public var state: SpotState {
            run?.cardState ?? fixedState
        }

        @MainActor public func face(on size: SpotSize) -> ViewTree? {
            guard item == nil || item?.card != nil, state.face.draws(on: size) else { return nil }
            guard item != nil || (spot.shape.rows ?? 1) <= size.rows else { return nil }
            return state.face
        }

        @MainActor public var isOn: Bool {
            run?.isOn ?? fixedState.isActive
        }

        @MainActor public var isActive: Bool {
            isOn || act != nil
        }

        @MainActor public var searchWord: String {
            run?.list.prompt ?? SearchPrompt.word(for: (run?.state ?? fixedState).title)
        }

        @MainActor public var shownState: SpotState {
            run?.shownCardState ?? fixedState
        }

        @MainActor public var act: ScriptCall? {
            run?.acts.first
        }

        @MainActor public var mainCommand: String? {
            kind == .list ? spot.mainCommand : nil
        }

        public static func == (lhs: Entry, rhs: Entry) -> Bool {
            lhs.id == rhs.id && lhs.item == rhs.item && lhs.sizeChoice == rhs.sizeChoice && lhs.panelChoice == rhs.panelChoice && lhs.isInSearch == rhs.isInSearch && lhs.wordChoices == rhs.wordChoices && lhs.cells == rhs.cells && lhs.defaultSize == rhs.defaultSize && lhs.role == rhs.role
                && lhs.run === rhs.run && lhs.fixedSpot == rhs.fixedSpot && lhs.fixedState == rhs.fixedState
        }
    }
}
