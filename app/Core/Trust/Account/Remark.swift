import Foundation

public struct Remark: Equatable, Sendable {
    public enum Tone: String, Sendable {
        case good, warn, bad, quiet
    }

    public let text: String
    public let symbol: String?
    public let tone: Tone
    public let detail: String?

    public init(_ text: String, symbol: String? = nil, tone: Tone = .quiet, detail: String? = nil) {
        self.text = text
        self.symbol = symbol
        self.tone = tone
        self.detail = detail
    }
}
