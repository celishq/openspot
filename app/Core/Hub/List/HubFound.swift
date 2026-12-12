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
}
