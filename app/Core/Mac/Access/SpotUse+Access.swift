import Foundation

extension SpotUse {
    private static let accessTable: [SpotUse: (needs: Set<MacAccess>, maybe: Set<MacAccess>)] = {
        let rules = CommandNoun.all.flatMap { $0.verbs.flatMap(\.rules) } + [ReadSources.browserRule, ReadSources.selectionRule, ReadSources.browserAct("")]
        var table: [SpotUse: (needs: Set<MacAccess>, maybe: Set<MacAccess>)] = [:]
        for use in SpotUse.allCases {
            let own = rules.filter { $0.use == use }
            let needs = own.reduce(Set<MacAccess>()) { $0.union($1.needs) }
            let maybe = own.reduce(Set<MacAccess>()) { $0.union($1.mayNeed) }
            table[use] = (needs, maybe.subtracting(needs))
        }
        return table
    }()

    public var needs: Set<MacAccess> {
        Self.accessTable[self]?.needs ?? []
    }

    public var mayNeed: Set<MacAccess> {
        Self.accessTable[self]?.maybe ?? []
    }
}
