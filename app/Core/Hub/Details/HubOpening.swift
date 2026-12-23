import Foundation

public struct HubOpening: Equatable, Sendable {
    let event: String
    public let title: String
    public var failure: String?
}
