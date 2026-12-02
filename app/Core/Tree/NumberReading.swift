import Foundation

public struct NumberReading: Equatable, Sendable {
    public let text: String
    public let bare: String
    public let unit: String?
    public let points: [Double]
    public let max: Double?
    public let scaledPoints: [Double?]
    public let isSeries: Bool
    public let look: NumberLook

    init(block: TextBlock) {
        let isSeries = block.fields.first?.key == BlockKind.series.word
        let lines = isSeries ? block.seriesPoints : TextBlock.points(in: block.values("value").first)
        let numbers = lines.map { Double($0).flatMap { $0.isFinite ? $0 : nil } }
        let unit = block.value("unit").flatMap { $0.isEmpty ? nil : $0 }
        let max = block.number("max")
        let points = numbers.compactMap { $0 }
        let isSplit = !isSeries && lines.count > 1
        let display = block.fields.last { $0.key == "display" }?.value
        let shown = display ?? (isSplit ? Self.sum(of: lines) : nil) ?? lines.last { Double($0)?.isFinite == true } ?? lines.last ?? ""
        let top = max ?? points.max() ?? 0
        self.unit = unit
        look = isSeries ? .stat : block.value("type").flatMap(NumberLook.init(type:)) ?? .stat
        self.points = points
        self.max = max
        bare = shown
        self.isSeries = isSeries
        scaledPoints = numbers.map { number in number.map { top > 0 ? Swift.min(Swift.max($0 / top, 0), 1) : 0 } }
        guard let unit, !shown.isEmpty, !shown.contains(unit) else {
            text = shown
            return
        }
        text = shown + (unit.first?.isLetter == true ? " " : "") + unit
    }

    public var shares: [Double] {
        guard !isSeries, max != nil || points.count > 1 else { return [] }
        return Self.shares(of: points, in: max ?? points.reduce(0, +))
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

    public var level: Double? {
        fill ?? (max == nil ? nil : scaledPoints.last ?? nil)
    }
}
