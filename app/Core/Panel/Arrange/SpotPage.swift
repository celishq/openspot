import Foundation

public struct SpotPage: Equatable, Sendable {
    public enum Tab: String, CaseIterable, Sendable {
        case settings
        case about
    }

    public let id: String
    public var tab: Tab
}
