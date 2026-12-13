import Foundation

public struct ReviewSentence: Equatable, Sendable {
    public let symbol: String
    public let words: String
    public var detail: String?
    public var access: MacAccess?
    public var owner: UseOwner?

    init(symbol: String, words: String, detail: String? = nil, access: MacAccess? = nil) {
        self.symbol = access?.symbol ?? symbol
        self.words = words
        self.detail = detail
        self.access = access
    }

    init(use: SpotUse, reason: String?) {
        self.init(symbol: use.symbol, words: use.deed, detail: reason.flatMap { $0.isEmpty ? nil : $0 }, access: MacAccess.allCases.first(where: use.needs.contains))
        owner = use.owner
    }
}
