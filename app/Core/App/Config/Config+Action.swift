extension Config {
    func actions(of spot: String) -> [KeptAction] {
        actions.filter { $0.spot == spot }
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
