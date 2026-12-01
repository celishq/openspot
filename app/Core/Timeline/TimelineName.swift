import Foundation

struct TimelineName: Equatable, Sendable {
    let text: String
    var isStart = false

    func matches(_ name: String) -> Bool {
        isStart ? name.hasPrefix(text) : name == text
    }
}
