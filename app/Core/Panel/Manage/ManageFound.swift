import Foundation

struct ManageFound: Equatable {
    var yours: [String: Int] = [:]
    var store: [String: Int] = [:]
    var pinned: [String: Int] = [:]
    var settings: [ManageItem] = []
    var settingsCount = 0

    static let none = ManageFound()

    func ranks(of group: ManageGroup, in tab: ManageTab) -> [String: Int] {
        group.id == ManageGroup.pinned ? pinned : tab == .store ? store : yours
    }
}
