import Foundation

struct HubFound: Equatable {
    var ranks: [HubTab: [String: Int]] = [:]
    var settings: [HubListItem] = []
    var settingsCount = 0

    static let none = HubFound()

    func elsewhere(than tab: HubTab) -> HubElsewhere? {
        HubTab.allCases
            .filter { $0 != tab }
            .map { HubElsewhere(tab: $0, count: count(in: $0)) }
            .filter { $0.count > 0 }
            .max { $0.count < $1.count }
    }

    private func count(in tab: HubTab) -> Int {
        (ranks[tab]?.count ?? 0) + (tab == .settings ? settingsCount : 0)
    }
}
