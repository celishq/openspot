import Foundation

struct ManageTabState: Equatable {
    var picked: String?
    var opened: String?
    var isAboutOpen = false
    var listOffset: CGFloat?
    var folded: Set<String> = []
}
