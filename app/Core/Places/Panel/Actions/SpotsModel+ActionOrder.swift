import Foundation

extension SpotsModel {
    func takeContextMenuOrders() {
        let next = contextMenuTypes().map { ContextMenuOrder(type: $0, actions: contextMenuActions(of: $0), sharedWith: sharedOrder(of: $0), isOwn: ownsOrder(of: $0)) }
        guard next != contextMenuOrders else { return }
        contextMenuOrders = next
        takeDemoMenu()
    }

    public func contextMenuTypes() -> [Thing.ContentType] {
        Thing.ContentType.allCases.filter { type in
            ownsOrder(of: type) || cards.contains { $0.spot.fault == nil && $0.spot.takingActions.contains { $0.names(type) } }
        }
    }

    public func contextMenuActions(of type: Thing.ContentType) -> [OrderedAction] {
        var actions: [OrderedAction] = []
        for card in cards where card.spot.fault == nil {
            for offer in card.spot.takingActions where offer.takes(type) {
                actions.append(OrderedAction(id: ActionOrder.id(of: offer.name, in: card.id), title: offer.title, spot: card.spot.name, action: .take(offer, by: card.id)))
            }
        }
        return ActionOrder.ranked(actions, by: actionOrder(of: type), id: \.id)
    }

    public func sharedOrder(of type: Thing.ContentType) -> Thing.ContentType? {
        guard config.actionOrder.lists[type] == nil, type != .file, type.counts(as: .file) else { return nil }
        return .file
    }

    public func ownsOrder(of type: Thing.ContentType) -> Bool {
        config.actionOrder.lists[type] != nil
    }

    public func orderActions(_ ids: [String], of type: Thing.ContentType) {
        asOnePress {
            try? write(.rest) { $0.order(actions: ActionOrder.closed(ids), for: type) }
        }
    }

    public func resetActionOrder(of type: Thing.ContentType) {
        asOnePress {
            try? write(.rest) { $0.order(actions: nil, for: type) }
        }
    }

    public func moveMenuRow(_ from: Int, to: Int) {
        asOnePress {
            guard let session = menuSession, let menu, let value = menuTarget?.thing, menu.shown.indices.contains(from), menu.shown.indices.contains(to), from != to,
                  let action = menu.shown[from].action, let moved = ActionOrder.id(of: action), let target = ActionOrder.id(of: menu.shown[to].action) else { return }
            let ids = ActionOrder.moved(moved, beside: target, after: from < to, in: contextMenuActions(of: value.type).map(\.id))
            try? write(.rest) { $0.order(actions: ids, for: value.type) }
            var answers = session.answers
            remake(session, answers: &answers)
            self.menu?.select(action)
        }
    }

    func actionOrder(of type: Thing.ContentType) -> [String] {
        config.actionOrder.list(for: type) ?? defaults.actionOrder.list(for: type) ?? []
    }
}
