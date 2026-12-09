import Foundation

struct ManageStop: Equatable {
    let tab: ManageTab
    let picked: String?
    var listOffset: CGFloat?

    func isSame(as other: ManageStop) -> Bool {
        tab == other.tab && picked == other.picked
    }
}
