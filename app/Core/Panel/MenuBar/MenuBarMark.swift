import Foundation

public struct MenuBarMark: Equatable, Sendable {
    public struct Count: Equatable, Sendable {
        public let tone: MetricValue.Tone?
        public let count: Int

        public init(tone: MetricValue.Tone?, count: Int) {
            self.tone = tone
            self.count = count
        }
    }

    public enum Content: Equatable, Sendable {
        case counts([Count])
        case text(String)
        case left(TimeLeft, title: String)
        case ring(fill: Double, title: String)
        case bars([Double?], title: String)
        case status(String)
        case icon
    }

    public static let barCount = 8

    public let symbol: String?
    public let tone: MetricValue.Tone?
    public let content: Content
    public let isStale: Bool
    public let summary: String

    public init(icon: String, name: String) {
        symbol = icon
        tone = nil
        isStale = false
        summary = name
        content = .icon
    }

    public init?(reading: MetricReading) {
        guard let value = reading.value, !value.isHidden else { return nil }
        symbol = value.left == nil ? reading.symbol : value.symbol
        tone = value.tone
        isStale = reading.isStale
        summary = value.title.isEmpty ? reading.label : "\(reading.label): \(value.title)"
        if let left = value.left {
            content = .left(left, title: value.title)
            return
        }
        switch reading.kind {
        case .rows:
            let rows = value.rows ?? []
            let tones: [MetricValue.Tone?] = [.bad, .warn, .good, nil]
            let counts = tones.compactMap { tone -> Count? in
                let count = rows.filter { $0.tone == tone }.count
                return count > 0 ? Count(tone: tone, count: count) : nil
            }
            content = counts.isEmpty ? .text(value.title) : .counts(counts)
        case .gauge:
            content = .ring(fill: value.number?.fill ?? 0, title: value.title)
        case .trend:
            content = .bars(Array((value.number?.scaledPoints ?? []).suffix(Self.barCount)), title: value.title)
        case .status:
            content = .status(value.title)
        case .value:
            content = .text(value.title)
        }
    }
}
