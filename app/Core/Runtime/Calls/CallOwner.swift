import Foundation

struct CallOwner {
    enum Taker: Equatable {
        case first
        case served(Int)
        case outside
        case dropped
    }

    static let first = 0

    private(set) var isFirstOpen = true

    mutating func take(_ marks: CallMarks, serves: (Int) -> Bool) -> (taker: Taker, ended: [Int]) {
        let isFirstOpen = isFirstOpen
        func isOpen(_ id: Int) -> Bool { id == Self.first ? isFirstOpen : serves(id) }
        let taker: Taker = switch marks.start.map(Self.number) {
        case .some(.some(let id)) where isOpen(id): id == Self.first ? .first : .served(id)
        case .some: .dropped
        case nil: isFirstOpen ? .first : .outside
        }
        var ended: [Int] = []
        for id in marks.ends.compactMap(Self.number) where isOpen(id) && !ended.contains(id) { ended.append(id) }
        if ended.contains(Self.first) { self.isFirstOpen = false }
        return (taker, ended)
    }

    private static func number(_ text: String) -> Int? {
        text.allSatisfy(\.isASCII) && text.allSatisfy(\.isNumber) ? Int(text) : nil
    }
}
