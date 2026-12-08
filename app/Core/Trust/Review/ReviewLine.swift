import Foundation

public struct ReviewLine: Equatable, Sendable {
    public let title: String
    public let words: [String]

    static let filesTitle = "Files"
    static let usesTitle = "Uses"
    static let asksTitle = "Permissions"
    static let needsTitle = "Needs"

    public var isFiles: Bool {
        title == Self.filesTitle
    }

    public var symbol: String {
        switch title {
        case Self.needsTitle: "shippingbox"
        case Self.usesTitle: "macbook"
        case Self.asksTitle: "lock.shield"
        case "Runs by itself": "clock.arrow.circlepath"
        case "Can also": "sparkles"
        case "Binds": "keyboard"
        case Self.filesTitle: "doc"
        default: "circle"
        }
    }

    public var isUses: Bool {
        title == Self.usesTitle
    }
}
