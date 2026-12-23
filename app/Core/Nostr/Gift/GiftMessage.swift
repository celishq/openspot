import Foundation

struct GiftMessage: Equatable, Sendable {
    static let removalKind = 5

    let id: String
    let kind: Int
    let sender: String
    let createdAt: Int
    let tags: [[String]]
    let content: String

    var isTakenBack: Bool {
        kind == Self.removalKind
    }

    func value(of name: String) -> String? {
        tags.first { $0.count >= 2 && $0[0] == name }?[1]
    }
}
