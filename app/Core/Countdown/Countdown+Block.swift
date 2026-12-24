import Foundation

extension Countdown {
    static let untilKey = "until"

    init?(block: TextBlock) {
        guard let end = block.value(Self.untilKey).flatMap({ try? Date($0, strategy: .iso8601) }) else { return nil }
        self = .running(until: end)
    }

    static func faults(in block: TextBlock) -> [String] {
        guard let text = block.value(untilKey), Countdown(block: block) == nil else { return [] }
        return ["the part \(block.fields.first?.value ?? "") has \(untilKey)=\(text), which is no time in ISO 8601, such as 2026-11-24T09:25:00+01:00"]
    }
}
