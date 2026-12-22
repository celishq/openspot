import Foundation

@MainActor
struct CommandIndex {
    private struct SlashRow {
        let spot: Spot
        let item: SpotItem
        let word: String
        let button: CommandAction?
    }

    private var list = ItemList()
    private var rows: [String: SlashRow] = [:]
    private var takingActions: [(spot: String, action: TakingAction)] = []
    private var fitting: (value: Thing, actions: [(spot: String, action: TakingAction)])?
    private(set) var fits = 0

    init() {}

    init(_ cards: [SpotsModel.Entry], aliases: [String: String] = [:]) {
        var items: [SpotItem] = []
        for card in cards where card.isFound && card.spot.fault == nil {
            let alias = aliases[card.id]
            let count = items.count
            func add(_ item: SpotItem, word: String, subtitle: String?, button: CommandAction?) {
                let id = SpotsModel.Entry(spot: card.spot, item: item).id
                items.append(SpotItem(title: item.title, subtitle: subtitle, run: id, keywords: [word, card.id] + [alias].compactMap { $0 }))
                rows[id] = SlashRow(spot: card.spot, item: item, word: word, button: button)
            }
            let commands = card.spot.host == nil ? card.spot.commands.map { (CommandAction.command($0), Icon(text: $0.icon), $0.detail) } : []
            let own = card.spot.frameActions.filter { $0.scope == .spot }.map { ($0, Icon?.none, String?.none) }
            for (action, icon, detail) in commands + own where action.placeholder != nil && action.confirm == nil {
                add(SpotItem(title: action.title, run: action.id, picture: icon), word: action.callName, subtitle: detail ?? card.state.title, button: action)
            }
            for (name, word) in card.spot.host == nil ? card.commandWords : [] {
                let action = CommandAction.word(name, shown: word)
                add(SpotItem(title: action.title, run: action.id), word: word, subtitle: card.state.title, button: action)
            }
            if items.count == count, let alias, card.spot.host == nil, card.spot.mainAct == .sheet {
                add(SpotItem(title: card.spot.name, run: "openspot.sheet"), word: alias, subtitle: card.state.subtitle, button: nil)
            }
        }
        list.replace(items)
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

    func entries(matching query: SearchQuery, first: String? = nil, text: String, limit: Int) -> [SpotsModel.Entry] {
        let found = query.matching(in: [list], limit: first == nil ? limit : .max).compactMap { rows[$0.item.run] }
        let ordered = first == nil ? found : found.filter { $0.spot.id == first } + found.filter { $0.spot.id != first }
        return ordered.prefix(limit).map { row in
            SpotsModel.Entry(spot: row.spot, item: row.item, role: .command, detail: text.isEmpty ? row.button?.placeholder : "With \"\(text)\"")
        }
    }

    func button(of entry: SpotsModel.Entry) -> CommandAction? {
        rows[entry.id]?.button
    }

    func word(of entry: SpotsModel.Entry) -> String? {
        rows[entry.id]?.word
    }
}
