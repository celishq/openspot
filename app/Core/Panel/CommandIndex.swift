import Foundation

@MainActor
struct CommandIndex {
    private var list = ItemList()
    private var buttons: [String: CommandAction] = [:]
    private var items: [String: SpotItem] = [:]
    private var spots: [String: Spot] = [:]
    private var takingActions: [(spot: String, action: TakingAction)] = []
    private var fitting: (value: Thing, actions: [(spot: String, action: TakingAction)])?
    private(set) var fits = 0
    private var aliases: [String: String] = [:]
    private var sheets: [String: String] = [:]

    init() {}

    init(_ cards: [SpotsModel.Entry], aliases: [String: String] = [:]) {
        self.aliases = aliases
        var rows: [SpotItem] = []
        for card in cards where card.isFound && card.spot.fault == nil {
            let alias = aliases[card.id].map { [$0] } ?? []
            let count = rows.count
            let commands = card.spot.host == nil ? card.spot.commands.map { (CommandAction.command($0), Icon(text: $0.icon), $0.detail) } : []
            let own = card.spot.frameActions.filter { $0.scope == .spot }.map { ($0, Icon?.none, String?.none) }
            for (action, icon, detail) in commands + own where action.placeholder != nil && action.confirm == nil {
                let item = SpotItem(title: action.title, run: action.id, picture: icon)
                let id = SpotsModel.Entry(spot: card.spot, item: item).id
                rows.append(SpotItem(title: action.title, subtitle: detail ?? card.state.title, run: id, keywords: [action.callName, card.id] + alias))
                buttons[id] = action
                items[id] = item
                spots[id] = card.spot
            }
            for (name, word) in card.spot.host == nil ? card.commandWords : [] {
                let action = CommandAction.word(name, shown: word)
                let item = SpotItem(title: action.title, run: action.id)
                let id = SpotsModel.Entry(spot: card.spot, item: item).id
                rows.append(SpotItem(title: action.title, subtitle: card.state.title, run: id, keywords: [word, card.id] + alias))
                buttons[id] = action
                items[id] = item
                spots[id] = card.spot
            }
            if rows.count == count, let word = alias.first, card.spot.host == nil, card.spot.mainAct == .sheet {
                let item = SpotItem(title: card.spot.name, run: "openspot.sheet")
                let id = SpotsModel.Entry(spot: card.spot, item: item).id
                rows.append(SpotItem(title: item.title, subtitle: card.state.subtitle, run: id, keywords: [word, card.id]))
                sheets[id] = word
                items[id] = item
                spots[id] = card.spot
            }
        }
        list.replace(rows)
        takingActions = cards.filter { $0.spot.fault == nil }.flatMap { card in card.spot.takingActions.map { (spot: card.id, action: $0) } }
    }

    mutating func takingActions(of value: Thing, order: [String] = []) -> [(spot: String, action: TakingAction)] {
        if fitting?.value != value {
            fits += 1
            fitting = (value, takingActions.filter { $0.action.fits(value) })
        }
        let rows = fitting?.actions ?? []
        let ranked = rows.filter(\.action.isPatterned) + rows.filter { !$0.action.isPatterned }
        return ActionOrder.ranked(ranked, by: order) { ActionOrder.id(of: $0.action.name, in: $0.spot) }
    }

    func entries(matching query: SearchQuery, text: String, limit: Int) -> [SpotsModel.Entry] {
        let aliased = aliases.first { query.rank(ofAlias: $0.value) == SearchQuery.aliasRank }?.key
        let matches = query.matching(in: [list], limit: aliased == nil ? limit : .max)
        let first = matches.filter { spots[$0.item.run]?.id == aliased }
        let rest = aliased == nil ? matches : matches.filter { spots[$0.item.run]?.id != aliased }
        return (aliased == nil ? rest : Array((first + rest).prefix(limit))).compactMap { match in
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
        } ?? sheets[entry.id]
    }
}
