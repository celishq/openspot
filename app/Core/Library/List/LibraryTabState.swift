import Foundation

struct LibraryTabState: Equatable {
    var picked: String?
    var listOffset: CGFloat?
    var folded: Set<String> = []
}
