import Foundation

struct HubTabState: Equatable {
    var picked: String?
    var listOffset: CGFloat?
    var folded: Set<String> = []
}
