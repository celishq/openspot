extension Sequence<SpotPlacement> {
    public func at(_ index: Int?) -> SpotPlacement? {
        first { $0.index == index }
    }
}
