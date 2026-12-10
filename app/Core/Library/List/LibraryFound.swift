import Foundation

struct LibraryFound: Equatable {
    var yours: [String: Int] = [:]
    var store: [String: Int] = [:]
    var pinned: [String: Int] = [:]
    var settings: [LibraryListItem] = []
    var settingsCount = 0

    static let none = LibraryFound()

    func ranks(of group: LibraryGroup, in tab: LibraryTab) -> [String: Int] {
        group.id == LibraryGroup.pinned ? pinned : tab == .store ? store : yours
    }
}
