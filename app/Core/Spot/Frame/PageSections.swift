struct PageSections {
    let all: [[TextBlock]]
    let others: [TextBlock]
    private let place: Int

    init(_ blocks: [TextBlock]) {
        var all: [[TextBlock]] = []
        var others: [TextBlock] = []
        var place: Int?
        var isInside = false
        for block in blocks {
            let isRow = BlockKind.item.holds(block)
            let isHeading = isRow && block.value(BlockKind.variantKey) == BlockKind.heading
            isInside = isHeading || isRow && isInside
            if isHeading {
                place = place ?? others.count
                all.append([block])
            } else if isInside {
                all[all.count - 1].append(block)
            } else {
                others.append(block)
            }
        }
        self.all = all
        self.others = others
        self.place = place ?? others.count
    }

    func named(_ heading: String?) -> [TextBlock]? {
        all.first { $0.first?.fields.first?.value == heading }
    }

    func replaced(by sections: [TextBlock]) -> [TextBlock] {
        Array(others[..<place]) + sections + others[place...]
    }
}
