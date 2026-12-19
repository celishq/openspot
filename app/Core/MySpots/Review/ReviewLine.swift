import Foundation

public struct ReviewLine: Equatable, Sendable {
    public let title: String
    public let words: [String]

    static let filesTitle = "Files"
    static let usesTitle = "Uses"
    static let asksTitle = "Permissions"
    static let needsTitle = "Needs"
}
