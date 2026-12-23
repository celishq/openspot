import Foundation

struct GiftMessage: Equatable {
    let id: String
    let sender: String
    let createdAt: Int
    let tags: [[String]]
    let content: String

    func value(of name: String) -> String? {
        tags.first { $0.count >= 2 && $0[0] == name }?[1]
    }
}
