import Foundation

struct HubStop: Equatable {
    let tab: HubTab
    let picked: String?
    let page: HubPage
    var listOffset: CGFloat?

    func isSame(as other: HubStop) -> Bool {
        tab == other.tab && picked == other.picked && page.isSame(as: other.page)
    }
}
