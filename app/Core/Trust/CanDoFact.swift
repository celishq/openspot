import Foundation

public struct CanDoFact: Equatable, Sendable {
    public let symbol: String
    public let words: String
    public var detail: String?
    public var access: MacAccess?
    public var owner: UseOwner?
    public var row: SpotCanDo.Row
    let subject: String

    var key: String {
        "\(row.rawValue.lowercased()).\(subject)"
    }

    var line: String {
        "\(row.rawValue): \(words)"
    }

    init(_ subject: String, symbol: String, words: String, detail: String? = nil, access: MacAccess? = nil, row: SpotCanDo.Row = .also) {
        self.subject = subject
        self.symbol = access?.symbol ?? symbol
        self.words = words
        self.detail = detail
        self.access = access
        self.row = row
    }

    init(use: SpotUse, reason: String?) {
        let object = use.object.map { $0.prefix(1).uppercased() + $0.dropFirst() }
        self.init("use.\(use.rawValue)", symbol: use.symbol, words: object ?? use.deed, detail: reason.flatMap { $0.isEmpty ? nil : $0 }, access: MacAccess.allCases.first(where: use.needs.contains), row: use.row)
        owner = use.owner
    }
}
