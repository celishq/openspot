import Foundation

extension SpotsModel {
    public func contextMenuTypes() -> [Subject.ContentType] {
        Subject.ContentType.allCases.filter { type in
            ownsOrder(of: type) || cards.contains { $0.spot.fault == nil && $0.spot.thingActions.contains { !$0.isDrop && $0.names(type) } }
        }
    }

    public func contextMenuActions(of type: Subject.ContentType) -> [OrderedAction] {
        var actions: [OrderedAction] = []
        for card in cards where card.spot.fault == nil {
            for offer in card.spot.thingActions where !offer.isDrop && offer.takes(type) {
                actions.append(OrderedAction(id: ActionOrder.id(of: offer.name, in: card.id), title: offer.title, spot: card.spot.name))
            }
        }
        let byID = Dictionary(actions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return Self.ordered(actions.map(\.id), by: actionOrder(of: type)).compactMap { byID[$0] }
    }

    public func sharedOrder(of type: Subject.ContentType) -> Subject.ContentType? {
        guard config.actionOrder.lists[type] == nil, type != .file, type.counts(as: .file) else { return nil }
        return .file
    }

    public func ownsOrder(of type: Subject.ContentType) -> Bool {
        config.actionOrder.lists[type] != nil
    }

    public func orderActions(_ ids: [String], of type: Subject.ContentType) {
        asOnePress {
            try? write(.rest) { $0.order(actions: ids + [ActionOrder.others], for: type) }
        }
    }

    public func resetActionOrder(of type: Subject.ContentType) {
        asOnePress {
            try? write(.rest) { $0.order(actions: nil, for: type) }
        }
    }

    public func moveMenuRow(_ from: Int, to: Int) {
        asOnePress {
            guard let session = menuSession, let menu, let value = menuTarget?.thing, menu.shown.indices.contains(from), menu.shown.indices.contains(to), from != to,
                  let action = menu.shown[from].action, case .take(let spot, let name) = action.kind,
                  case .take(let toSpot, let toName)? = menu.shown[to].action?.kind else { return }
            let moved = ActionOrder.id(of: name, in: spot)
            var ids = contextMenuActions(of: value.type).map(\.id).filter { $0 != moved }
            let place = ids.firstIndex(of: ActionOrder.id(of: toName, in: toSpot)).map { from < to ? $0 + 1 : $0 } ?? ids.count
            ids.insert(moved, at: place)
            try? write(.rest) { $0.order(actions: ids + [ActionOrder.others], for: value.type) }
            var answers = session.answers
            remake(session, answers: &answers)
            self.menu?.select(action)
        }
    }

    func actionOrder(of type: Subject.ContentType) -> [String] {
        config.actionOrder.list(for: type) ?? defaultActionOrder.list(for: type) ?? []
    }
}
