extension ItemList {
    public func takes(_ item: SpotItem) -> Bool {
        picked != nil && RowSelection.takes(item)
    }

    func acted(on item: SpotItem?, isAlone: Bool = false) -> [SpotItem] {
        guard let picked else { return [] }
        if !picked.items.isEmpty, !isAlone || item.map({ picked.holds($0.run) }) != false { return picked.items }
        return [item].compactMap(\.self).filter(takes)
    }
}
