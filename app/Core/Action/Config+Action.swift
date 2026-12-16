extension Config {
    func actions(of spot: String) -> [KeptAction] {
        actions.filter { $0.spot == spot }
    }

    func keptActions(of spot: String) -> KeptActions {
        KeptActions(spot: spot, actions: actions(of: spot), keys: commandKeys(of: spot))
    }

    mutating func restore(_ before: KeptActions) {
        guard keptActions(of: before.spot) != before else { return }
        actions = actions.filter { $0.spot != before.spot } + before.actions
        for key in commandKeys(of: before.spot) where !before.keys.contains(where: { $0.act == key.act }) { assign(nil, to: key.spot, act: key.act) }
        for key in before.keys { assign(key.trigger, to: key.spot, act: key.act) }
    }

    private func commandKeys(of spot: String) -> [GlobalKey] {
        keys.filter { key in
            if case .command = key.act { key.spot == spot } else { false }
        }
    }

    public mutating func add(_ action: KeptAction) {
        guard let place = actions.firstIndex(where: { $0.spot == action.spot && $0.id == action.id }) else { return actions.append(action) }
        let old = actions[place]
        var next = action
        if !old.isRemoved {
            next.title = action.title ?? old.title
            next.icon = action.icon ?? old.icon
            next.value = action.value ?? old.value
        }
        actions[place] = next
    }

    public mutating func remove(action id: String, of spot: String, isDeclared: Bool) {
        actions.removeAll { $0.spot == spot && $0.id == id }
        if isDeclared { actions.append(KeptAction(spot: spot, id: id, isRemoved: true)) }
        assign(nil, to: spot, act: .command(id))
    }
}
