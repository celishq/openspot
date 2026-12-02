import Foundation

public struct NumberReading: Equatable, Sendable {
    public let text: String
    public let bare: String
    public let unit: String?
    public let points: [Double?]
    public let max: Double?
    public let parts: [NumberPart]
    public let isSeries: Bool
    public let look: NumberLook

    init(block: TextBlock) {
        let isSeries = block.fields.first?.key == BlockKind.series.word
        let pieces = block.children.filter { $0.fields.first?.key == BlockKind.part.word }
        let lines = isSeries ? block.seriesPoints : pieces.isEmpty ? TextBlock.points(in: block.values("value").first) : pieces.map { $0.value("value") ?? "" }
        let numbers = lines.map { Double($0).flatMap { $0.isFinite ? $0 : nil } }
        let unit = block.value("unit").flatMap { $0.isEmpty ? nil : $0 }
        let max = block.number("max")
        let isSplit = !isSeries && lines.count > 1
        let display = block.fields.last { $0.key == "display" }?.value
        let shown = display ?? (isSplit ? Self.sum(of: lines) : nil) ?? lines.last { Double($0)?.isFinite == true } ?? lines.last ?? ""
        self.unit = unit
        look = isSeries ? .stat : block.value("type").flatMap(NumberLook.init(type:)) ?? .stat
        self.points = numbers
        self.max = max
        bare = shown
        self.isSeries = isSeries
        let colors = PartColor.list(block.value("color"))
        let values = numbers.map { $0 ?? 0 }
        let whole = max ?? (isSplit ? values.reduce(0, +) : 0)
        var used = 0.0
        parts = isSeries ? [] : lines.indices.map { index in
            let piece = pieces.indices.contains(index) ? pieces[index] : nil
            let share = whole > 0 ? Swift.min(Swift.max(values[index] / whole, 0), 1 - used) : 0
            defer { used += share }
            let named = piece.flatMap { $0.value("color").flatMap(PartColor.init(text:)) } ?? (colors.indices.contains(index) ? colors[index] : nil)
            return NumberPart(
                title: piece.flatMap { $0.value("title") ?? $0.fields.first?.value },
                text: piece?.value("display") ?? Self.written(lines[index], unit: unit),
                color: named ?? (isSplit ? .accent : nil),
                from: used,
                share: share,
                strength: named == nil && isSplit ? SpotTokens.partShades[Swift.min(index, SpotTokens.partShades.count - 1)] : 1
            )
        }
        text = Self.written(shown, unit: unit)
    }

    public var scaledPoints: [Double?] {
        let top = max ?? points.compactMap { $0 }.max() ?? 0
        return points.map { point in point.map { top > 0 ? Swift.min(Swift.max($0 / top, 0), 1) : 0 } }
    }

    private static func written(_ shown: String, unit: String?) -> String {
        guard let unit, !shown.isEmpty, !shown.contains(unit) else { return shown }
        return shown + (unit.first?.isLetter == true ? " " : "") + unit
    }

    public var fill: Double? {
        guard !isSeries, max != nil || parts.count > 1, let last = parts.last else { return nil }
        return last.to
    }

    private static func sum(of lines: [String]) -> String? {
        let numbers = lines.compactMap(Double.init)
        guard numbers.count == lines.count else { return nil }
        let places = lines.map { $0.split(separator: ".").dropFirst().first?.count ?? 0 }.max() ?? 0
        return String(format: "%.\(places)f", numbers.reduce(0, +))
    }
}
