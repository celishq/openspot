import Foundation

struct ShownAnswer {
    private static let age: TimeInterval = 5

    var frame: Frame
    var mark: FrameMark?
    var input: SearchRowsInput?
    var time: Date?

    func repeats(_ text: String) -> Bool {
        mark?.marks(text) == true
    }

    func isFresh(at now: Date) -> Bool {
        time.map { now.timeIntervalSince($0) < Self.age } ?? false
    }
}
