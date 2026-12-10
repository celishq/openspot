import Foundation

public enum LibraryTab: String, CaseIterable, Sendable {
    case library
    case store

    public var title: String {
        switch self {
        case .library: "Library"
        case .store: "Store"
        }
    }

    public var symbol: String {
        switch self {
        case .library: "books.vertical"
        case .store: "bag"
        }
    }
}
