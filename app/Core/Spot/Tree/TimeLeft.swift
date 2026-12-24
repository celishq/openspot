import Foundation

public struct TimeLeft: Equatable, Sendable {
    static let key = "until"
    static let lastMinute = 60

    public let end: Date

    init(end: Date) {
        self.end = end
    }

    init?(block: TextBlock) {
        guard let end = block.value(Self.key).flatMap({ try? Date($0, strategy: .iso8601) }) else { return nil }
        self.init(end: end)
    }

    static func faults(in block: TextBlock) -> [String] {
        guard let text = block.value(key), TimeLeft(block: block) == nil else { return [] }
        return ["the part \(block.fields.first?.value ?? "") has \(key)=\(text), which is no time in ISO 8601, such as 2026-11-24T09:25:00+01:00"]
    }

    public func seconds(at time: Date) -> Int {
        max(0, Int((end.timeIntervalSince(time) - 0.001).rounded(.up)))
    }

    public func text(at time: Date) -> String {
        let seconds = seconds(at: time)
        let (minutes, rest) = (seconds / 60, String(format: "%02d", seconds % 60))
        return minutes < 60 ? "\(minutes):\(rest)" : "\(minutes / 60):\(String(format: "%02d", minutes % 60)):\(rest)"
    }

    public func isEnding(at time: Date) -> Bool {
        seconds(at: time) <= Self.lastMinute
    }

    public func nextTick(after time: Date) -> Date? {
        let seconds = seconds(at: time)
        return seconds > 0 ? end.addingTimeInterval(-Double(seconds - 1)) : nil
    }
}
