public struct HubOutline: Equatable, Sendable {
    let ids: [String?]

    init(groups: [HubGroup] = [], elsewhere: HubElsewhere? = nil) {
        ids = groups.flatMap { group in
            [nil] + (group.isFolded ? [] : (group.state == nil ? [] : [nil]) + group.items.map(\.id) + (group.showAll == nil ? [] : [nil]))
        } + (elsewhere == nil ? [] : [nil])
    }

    func id(at index: Int, in count: Int) -> String? {
        count == ids.count && ids.indices.contains(index) ? ids[index] : nil
    }

    func index(of id: String, in count: Int) -> Int? {
        count == ids.count ? ids.firstIndex(of: id) : nil
    }
}
