import Foundation

public struct OrderedAction: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let spot: String
    let action: CommandAction
}
