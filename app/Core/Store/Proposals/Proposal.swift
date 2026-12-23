import Foundation

public struct Proposal: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case opening
        case failed(String)
        case waiting
        case judging(StoreVerdict)
        case judged(StoreVerdict)
    }

    let event: String
    public let title: String
    var item: String?
    public internal(set) var state = State.opening

    static func isEvent(_ text: String) -> Bool {
        text.count == 64 && text.allSatisfy { $0.isHexDigit && !$0.isUppercase }
    }

    var isOpening: Bool {
        switch state {
        case .opening, .failed: true
        case .waiting, .judging, .judged: false
        }
    }

    var isJudged: Bool {
        if case .judged = state { true } else { false }
    }
}
