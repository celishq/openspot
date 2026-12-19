import Foundation

public struct TimelineSection: Identifiable, Equatable, Sendable {
    public let title: String
    public let records: [TimelineRecord]

    public var id: String {
        title
    }
}
