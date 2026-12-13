import Foundation

public struct ReminderFields: Equatable, Sendable {
    public let url: String?
    public let notes: String
    public let at: String?
    public let list: String?
    public let isAlerted: Bool

    public init(url: String? = nil, notes: String = "", at: String? = nil, list: String? = nil, isAlerted: Bool = true) {
        self.url = url
        self.notes = notes
        self.at = at
        self.list = list
        self.isAlerted = isAlerted
    }
}
