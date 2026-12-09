import Foundation

struct ManageTabState: Equatable {
    var picked: String?
    var listOffset: CGFloat?
    var folded: Set<String> = []
}
