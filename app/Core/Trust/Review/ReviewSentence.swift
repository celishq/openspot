import Foundation

public struct ReviewSentence: Equatable, Sendable {
    public let symbol: String
    public let words: String
    public var access: MacAccess?

    init(symbol: String, words: String, access: MacAccess? = nil) {
        self.symbol = access?.symbol ?? symbol
        self.words = words
        self.access = access
    }

    init(use: SpotUse) {
        self.init(symbol: use.symbol, words: use.deed, access: MacAccess.allCases.first(where: use.needs.contains))
    }
}
