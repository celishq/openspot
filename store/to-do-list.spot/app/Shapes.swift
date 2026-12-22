import SwiftUI

/// Numbers that look random and are the same for the same seed, so an edge is torn once.
struct Chance: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}

/// A tick.
struct Check: Shape {
    func path(in area: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: area.minX + area.width * 0.08, y: area.minY + area.height * 0.55))
            path.addLine(to: CGPoint(x: area.minX + area.width * 0.38, y: area.minY + area.height * 0.86))
            path.addLine(to: CGPoint(x: area.minX + area.width * 0.94, y: area.minY + area.height * 0.14))
        }
    }
}

/// A box drawn by hand.
struct Wobble: Shape {
    let seed: UInt64

    func path(in area: CGRect) -> Path {
        var chance = Chance(seed)
        func near(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x + .random(in: -0.9...0.9, using: &chance), y: y + .random(in: -0.9...0.9, using: &chance)) }
        let corners = [near(area.minX, area.minY), near(area.maxX, area.minY), near(area.maxX, area.maxY), near(area.minX, area.maxY)]
        return Path { path in
            path.move(to: corners[0])
            for index in 1...4 {
                let from = corners[index - 1], to = index == 4 ? near(area.minX, area.minY) : corners[index]
                path.addQuadCurve(to: to, control: near((from.x + to.x) / 2, (from.y + to.y) / 2))
            }
        }
    }
}

/// A sticker held by its top, whose foot bends off the wall.
struct Bent: Shape {
    func path(in area: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: area.minX, y: area.minY))
            path.addLine(to: CGPoint(x: area.maxX, y: area.minY))
            path.addQuadCurve(to: CGPoint(x: area.maxX - 2, y: area.maxY - 7), control: CGPoint(x: area.maxX, y: area.maxY - area.height * 0.3))
            path.addQuadCurve(to: CGPoint(x: area.minX + 1, y: area.maxY), control: CGPoint(x: area.midX, y: area.maxY + 1))
            path.addQuadCurve(to: CGPoint(x: area.minX, y: area.minY), control: CGPoint(x: area.minX, y: area.maxY - area.height * 0.3))
        }
    }
}
