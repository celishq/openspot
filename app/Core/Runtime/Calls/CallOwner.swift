import Foundation

struct CallOwner {
    static let first = 0

    private(set) var isFirstOpen = true
    private var printing: Int?

    mutating func take(_ marks: CallMarks) -> (owner: Int?, ended: [Int]) {
        let wasOpen = isFirstOpen
        if let start = marks.start.flatMap(Int.init) { printing = start }
        var ended = marks.ends.compactMap(Int.init)
        if marks.hasEnd, marks.ends.isEmpty { ended.append(Self.first) }
        let owner = ended.first ?? printing ?? (isFirstOpen ? Self.first : nil)
        for id in ended {
            if printing == id { printing = nil }
            if id == Self.first { isFirstOpen = false }
        }
        return (owner == Self.first && !wasOpen ? nil : owner, ended)
    }
}
