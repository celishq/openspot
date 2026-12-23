import SwiftUI

/// The mark before a to-do, in the hand of its look.
struct TickBox: View {
    let done: Bool
    let box: Style.Box
    let ink: Color
    let seed: UUID

    var body: some View {
        switch box {
        case .drawn:
            ZStack {
                Wobble(seed: seed.hashed).stroke(ink.opacity(0.75), style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                Check().trim(from: 0, to: done ? 1 : 0).stroke(ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)).padding(-2).offset(x: 2, y: -2)
            }
            .frame(width: 13, height: 13)
        case .square:
            let edge = RoundedRectangle(cornerRadius: 4, style: .continuous)
            ZStack {
                edge.fill(.primary.opacity(0.06))
                edge.strokeBorder(.primary.opacity(0.25), lineWidth: 1)
                edge.fill(ink).opacity(done ? 1 : 0)
                Check().trim(from: 0, to: done ? 1 : 0).stroke(.white, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)).padding(3.5)
            }
        case .disc:
            ZStack {
                Circle().strokeBorder(ink.opacity(0.45), lineWidth: 1.4)
                Circle().fill(ink).scaleEffect(done ? 1 : 0.01)
                Check().trim(from: 0, to: done ? 1 : 0).stroke(style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)).blendMode(.destinationOut).padding(4)
            }
            .compositingGroup()
        }
    }
}

private extension UUID {
    /// The same number for the same to-do at each start.
    var hashed: UInt64 { UInt64(uuid.0) << 16 | UInt64(uuid.5) << 8 | UInt64(uuid.11) }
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
