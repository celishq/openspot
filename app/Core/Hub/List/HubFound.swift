import Foundation

struct HubFound: Equatable {
    var yours: [String: Int] = [:]
    var store: [String: Int] = [:]
    var pinned: [String: Int] = [:]
    var settings: [HubListItem] = []
    var settingsCount = 0

    static let none = HubFound()

    func ranks(of group: HubGroup, in tab: HubTab) -> [String: Int] {
        group.id == HubGroup.pinned ? pinned : tab == .store ? store : yours
    }

    func elsewhere(than tab: HubTab) -> HubElsewhere? {
        HubTab.allCases
            .filter { $0 != tab }
            .map { HubElsewhere(tab: $0, count: count(in: $0)) }
            .filter { $0.count > 0 }
            .max { $0.count < $1.count }
    }

    private func count(in tab: HubTab) -> Int {
        switch tab {
        case .settings: pinned.count + settingsCount
        case .spots: yours.count
        case .store: store.count
        }
    }
}
