import Foundation

struct FloatHold: Equatable, Sendable {
    static let tapLimit: TimeInterval = 0.35
    static let cycleDelay: TimeInterval = 0.5
    static let cyclePause: TimeInterval = 0.125
    let spot: String
    let since: Date
    var taps = 0

    func pastes(at now: Date) -> Bool {
        taps > 0 || now.timeIntervalSince(since) >= Self.tapLimit
    }
}
