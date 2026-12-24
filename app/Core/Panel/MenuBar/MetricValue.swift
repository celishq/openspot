import Foundation

public struct MetricValue: Equatable, Sendable {
    public enum Tone: String, Sendable {
        case good
        case warn
        case bad

        public init?(color: PartColor?) {
            switch color {
            case .good: self = .good
            case .warn: self = .warn
            case .bad: self = .bad
            default: return nil
            }
        }
    }

    public struct Row: Equatable, Sendable {
        public let title: String
        public let detail: String?
        public let tone: Tone?

        public init(title: String, detail: String? = nil, tone: Tone? = nil) {
            self.title = title
            self.detail = detail
            self.tone = tone
        }
    }

    public let title: String
    public let detail: String?
    public let symbol: String?
    public let tone: Tone?
    public let number: NumberReading?
    public let rows: [Row]?
    public let isHidden: Bool
    public let left: TimeLeft?

    public init(
        title: String,
        detail: String? = nil,
        symbol: String? = nil,
        tone: Tone? = nil,
        number: NumberReading? = nil,
        rows: [Row]? = nil,
        isHidden: Bool = false,
        left: TimeLeft? = nil
    ) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self.tone = tone
        self.number = number
        self.rows = rows
        self.isHidden = isHidden
        self.left = left
    }

    public init?(output: Frame) {
        let main = output.metric?.fields.first?.value
        let rows = output.items.filter { $0.run != main }.map { Row(title: $0.title, detail: $0.subtitle, tone: Tone(color: $0.dot)) }
        guard let block = output.metric else {
            guard output.errors.isEmpty || !rows.isEmpty else { return nil }
            self.init(title: rows.isEmpty ? "–" : String(rows.count), rows: rows.isEmpty ? nil : rows, isHidden: rows.isEmpty)
            return
        }
        if let left = output.valueKind == .number ? NumberReading(block: block).left : TimeLeft(block: block) {
            self.init(title: block.value("title") ?? "", symbol: Icon(text: block.value("icon"))?.symbol, left: left)
            return
        }
        let number = output.valueKind == .number || output.valueKind == .series ? NumberReading(block: block) : nil
        let shown = number?.text ?? block.value("title") ?? block.value("value")
        guard let title = shown.flatMap({ $0.isEmpty ? nil : $0 }) ?? (rows.isEmpty ? nil : String(rows.count)) else { return nil }
        self.init(
            title: title,
            detail: number == nil ? block.value("detail") : block.value("title"),
            symbol: Icon(text: block.value("icon"))?.symbol,
            tone: Tone(color: block.value("color").flatMap(PartColor.init(text:))),
            number: number,
            rows: rows.isEmpty ? nil : rows
        )
    }

    public var kind: MetricKind {
        if rows != nil { return .rows }
        if number?.look != .stat, number?.fill != nil { return .gauge }
        if number?.look == .series { return .trend }
        return tone != nil && symbol == nil ? .status : .value
    }
}
