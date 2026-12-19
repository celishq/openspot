import Foundation

public struct ReviewLine: Equatable, Sendable {
    public let section: ReviewSection
    public let words: [String]

    public var title: String {
        section.rawValue
    }
}
