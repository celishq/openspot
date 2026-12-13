import Foundation

public struct SettingsNote: Equatable, Sendable {
    public let id = UUID()
    public let words: String
}
