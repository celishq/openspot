import Foundation

struct HubStop: Equatable {
    let tab: HubTab
    let picked: String?
    var page: SettingsPage?
    var listOffset: CGFloat?

    func isSame(as other: HubStop) -> Bool {
        tab == other.tab && picked == other.picked && page == other.page
    }
}
