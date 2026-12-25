import Foundation

struct HubTabState: Equatable {
    var picked: String?
    var page = HubPage.overview
    var listOffset: CGFloat?
    var folded: Set<HubGroup.Kind> = []
}
