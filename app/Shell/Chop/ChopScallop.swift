import OpenspotCore
import SwiftUI

struct ChopScallop: Shape {
    func path(in rect: CGRect) -> Path {
        let reach = min(rect.width, rect.height) / 2
        var path = Path()
        for index in 0..<Chop.outlineLobes {
            let turn = CGAffineTransform(translationX: rect.midX, y: rect.midY).scaledBy(x: reach, y: reach)
                .rotated(by: .pi * 2 * Double(index) / Double(Chop.outlineLobes))
            let lobe = Chop.outlineLobe.map { $0.applying(turn) }
            if index == 0 { path.move(to: lobe[0]) } else { path.addLine(to: lobe[0]) }
            path.addCurve(to: lobe[3], control1: lobe[1], control2: lobe[2])
            path.addLine(to: lobe[4])
            path.addCurve(to: lobe[7], control1: lobe[5], control2: lobe[6])
        }
        path.closeSubpath()
        return path
    }
}
