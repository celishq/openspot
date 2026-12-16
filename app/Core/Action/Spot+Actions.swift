extension Spot {
    public var changer: Manifest.Action? {
        self.commands.first(where: \.changes)
    }

    func isChangeable(_ id: String) -> Bool {
        self.addedActions.contains(id) || changer != nil && self.commands.contains { $0.id == id && $0.value != nil }
    }

    func taking(actions kept: [KeptAction]) -> Spot {
        let own = kept.filter { $0.spot == self.id }
        guard !own.isEmpty, self.host == nil, !self.isDraft else { return self }
        let changed = { (actions: [Manifest.Action]) in
            actions.compactMap { action in
                guard let kept = own.first(where: { $0.id == action.id }) else { return action }
                return kept.isRemoved ? nil : action.taking(kept)
            }
        }
        let added = own.filter { kept in !kept.isRemoved && kept.title != nil && !self.actions.contains { $0.id == kept.id } }
        let actions = added.compactMap { Manifest.Action($0) }
        var spot = self
        spot.actions = changed(self.actions) + actions
        spot.commands = changed(self.commands) + actions
        spot.addedActions = Set(actions.map(\.id))
        return spot
    }
}
