import Foundation

struct ManageStop: Equatable {
    let tab: ManageTab
    let picked: String?
    let opened: String?
    let isAboutOpen: Bool
    var listOffset: CGFloat?

    func isSame(as other: ManageStop) -> Bool {
        tab == other.tab && picked == other.picked && opened == other.opened
    }
}
