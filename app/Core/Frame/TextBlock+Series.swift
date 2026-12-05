import Foundation

extension TextBlock {
    static let keptPoints = 60
    static let mostPoints = 600
    static let addKey = "add"

    var seriesPoints: [String] {
        let keep = number("keep").map { Int(Swift.min(Swift.max($0, 1), Double(Self.mostPoints))) } ?? Self.keptPoints
        return Array((values("value") + values(Self.addKey)).suffix(keep))
    }

    func addingPoints() -> TextBlock {
        guard fields.first?.key == BlockKind.series.word, value(Self.addKey) != nil else { return self }
        let points = seriesPoints.map { Field(key: "value", value: $0) }
        var next = fields.filter { $0.key != "value" && $0.key != Self.addKey }
        next.insert(contentsOf: points, at: Swift.min(1, next.count))
        return TextBlock(fields: next, firstLine: firstLine, children: children)
    }
}
