import Foundation

public struct SettingsFact: Hashable, Sendable {
    public let text: String
    public let symbol: String
    public let isWarning: Bool
    public let detail: String

    init(_ text: String, _ symbol: String, detail: String = "", isWarning: Bool = false) {
        self.text = text
        self.symbol = symbol
        self.detail = detail
        self.isWarning = isWarning
    }
}
