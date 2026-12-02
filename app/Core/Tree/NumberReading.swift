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
        parts = isSeries ? [] : lines.indices.map { index in
            let piece = pieces.indices.contains(index) ? pieces[index] : nil
            let line = lines[index]
            return NumberPart(
                title: piece.flatMap { $0.value("title") ?? $0.fields.first?.value },
                text: piece?.value("display") ?? Self.written(line, unit: unit),
                color: piece.flatMap { $0.value("color").flatMap(PartColor.init(text:)) } ?? (colors.indices.contains(index) ? colors[index] : nil)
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

    public var shares: [Double] {
        let values = points.compactMap { $0 }
        guard !isSeries, max != nil || values.count > 1 else { return [] }
        return Self.shares(of: values, in: max ?? values.reduce(0, +))
    }

    public var fill: Double? {
        shares.isEmpty ? nil : shares.reduce(0, +)
    }

    private static func shares(of points: [Double], in whole: Double) -> [Double] {
        guard whole > 0 else { return [] }
        var used = 0.0
        return points.map { point in
            let share = Swift.min(Swift.max(point / whole, 0), 1 - used)
            used += share
            return share
        }
    }

    private static func sum(of lines: [String]) -> String? {
        let numbers = lines.compactMap(Double.init)
        guard numbers.count == lines.count else { return nil }
        let places = lines.map { $0.split(separator: ".").dropFirst().first?.count ?? 0 }.max() ?? 0
        return String(format: "%.\(places)f", numbers.reduce(0, +))
    }
}
