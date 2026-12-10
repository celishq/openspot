import Foundation

struct LibraryStop: Equatable {
    let tab: LibraryTab
    let picked: String?
    var page: SettingsPage?
    var listOffset: CGFloat?

    func isSame(as other: LibraryStop) -> Bool {
        tab == other.tab && picked == other.picked && page == other.page
    }
}
