import Foundation

public struct LibraryElsewhere: Equatable, Sendable {
    public let tab: LibraryTab
    public let count: Int

    public var title: String {
        let place = tab == .store ? "the Store" : "Your Library"
        return "\(count) \(count == 1 ? "Result" : "Results") in \(place)"
    }
}
