import Foundation

extension Chop {
    public static let depths = 0...deepest
    public static let shines = 0.0...1.0

    public func with(relief: Relief? = nil, depth: Double? = nil, finish: Finish? = nil, shine: Double? = nil) -> Chop {
        Chop(
            shape: shape, body: body, art: art, symbol: symbol, relief: relief ?? self.relief,
            depth: depth.map { min(max($0, Self.depths.lowerBound), Self.depths.upperBound) } ?? self.depth, finish: finish ?? self.finish,
            shine: shine.map { min(max($0, Self.shines.lowerBound), Self.shines.upperBound) } ?? self.shine, mask: mask
        )
    }

    var levels: [(String, String)] {
        [("relief", relief.rawValue), ("depth", Self.word(depth)), ("finish", finish.rawValue), ("shine", Self.word(shine))]
    }

    private static func word(_ level: Double) -> String {
        level == level.rounded() ? String(Int(level)) : String(format: "%.2f", level)
    }
}
