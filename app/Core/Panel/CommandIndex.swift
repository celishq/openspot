import Foundation

@MainActor
struct CommandIndex {
    private var list = ItemList()
    private var buttons: [String: CommandAction] = [:]
    private var items: [String: SpotItem] = [:]
    private var spots: [String: Spot] = [:]
    private var thingActions = ItemList()
    private var thingActionRows: [String: (spot: String, action: ThingAction)] = [:]
    private var fitting: (value: Subject, runs: Set<String>)?
    private(set) var leads: [String] = []
    private(set) var fits = 0

    init() {}

    init(_ cards: [SpotsModel.Entry]) {
        var rows: [SpotItem] = []
        for card in cards where card.isFound && card.spot.fault == nil {
            let commands = card.spot.host == nil ? card.spot.commands.map { (CommandAction.command($0), Icon(text: $0.icon)) } : []
            let own = card.spot.frameActions.filter { $0.scope == .spot }.map { ($0, Icon?.none) }
            for (action, icon) in commands + own where action.placeholder != nil && action.confirm == nil {
                let item = SpotItem(title: action.title, run: action.id, picture: icon)
                let id = SpotsModel.Entry(spot: card.spot, item: item).id
                rows.append(SpotItem(title: action.title, subtitle: card.state.title, run: id, keywords: [action.callName, card.id]))
                buttons[id] = action
                items[id] = item
                spots[id] = card.spot
            }
            for (name, word) in card.spot.host == nil ? card.commandWords : [] {
                let action = CommandAction.word(name, shown: word)
                let item = SpotItem(title: action.title, run: action.id)
                let id = SpotsModel.Entry(spot: card.spot, item: item).id
                rows.append(SpotItem(title: action.title, subtitle: card.state.title, run: id, keywords: [word, card.id]))
                buttons[id] = action
                items[id] = item
                spots[id] = card.spot
            }
        }
        list.replace(rows)
        var chipRows: [SpotItem] = []
        for card in cards where card.spot.fault == nil {
            for action in card.spot.thingActions {
                let run = "\(card.id)\n\(action.name)"
                thingActionRows[run] = (card.id, action)
                let keywords = action.isDrop ? card.spot.keywords : [card.spot.name] + card.spot.keywords
                chipRows.append(SpotItem(title: action.title, subtitle: action.detail, run: run, keywords: keywords))
            }
        }
        thingActions.replace(chipRows)
        let leading = cards.filter { $0.spot.fault == nil }.flatMap { card in card.spot.thingActions.compactMap { action in action.leads.map { (ActionOrder.id(of: action.name, in: card.id), $0) } } }
        leads = leading.sorted { ($0.1, $0.0) < ($1.1, $1.0) }.map(\.0) + (leading.isEmpty ? [] : [ActionOrder.others])
    }

    mutating func thingActions(of value: Subject, matching query: SearchQuery?, limit: Int, order: [String] = []) -> [(spot: String, action: ThingAction)] {
        let list = thingActions
        if fitting?.value != value {
            fits += 1
            fitting = (value, Set(thingActionRows.filter { $0.value.action.fits(value) }.keys))
        }
        let runs = fitting?.runs ?? []
        let rows = (query.map { $0.matching(in: [list]).map(\.item) } ?? list.all).filter { runs.contains($0.run) }.compactMap { thingActionRows[$0.run] }
        let actions = rows.filter { !$0.action.isDrop }
        let ranked = actions.filter(\.action.isPatterned) + actions.filter { !$0.action.isPatterned }
        let spots = Set(ranked.map(\.spot))
        let all = ranked + rows.filter { $0.action.isDrop && !spots.contains($0.spot) }
        return Array(ActionOrder.ranked(all, by: order) { ActionOrder.id(of: $0.action.name, in: $0.spot) }.prefix(limit))
    }

    func entries(matching query: SearchQuery, text: String, limit: Int) -> [SpotsModel.Entry] {
        query.matching(in: [list], limit: limit).compactMap { match in
            guard let spot = spots[match.item.run], let item = items[match.item.run] else { return nil }
            let detail = text.isEmpty ? buttons[match.item.run]?.placeholder : "With \"\(text)\""
            return SpotsModel.Entry(spot: spot, item: item, role: .command, detail: detail)
        }
    }

    func button(of entry: SpotsModel.Entry) -> CommandAction? {
        buttons[entry.id]
    }

    func word(of entry: SpotsModel.Entry) -> String? {
        buttons[entry.id].map { action in
            if case .word = action.kind { action.title } else { action.callName }
        }
    }
}
