import SwiftUI

extension Style {
    /// A sticker, written by hand.
    @MainActor static func sticker(_ color: StickerColor) -> Style {
        let ink = color.ink
        return Style(material: AnyView(StickerPaper(color: color)), isPaper: true, insets: EdgeInsets(top: 26, leading: 20, bottom: 26, trailing: 20), titleFont: .custom("Noteworthy-Bold", size: 17), font: NSFont(name: "Noteworthy-Light", size: 15.5) ?? .systemFont(ofSize: 15), ink: ink, faint: ink.opacity(0.42), tick: ink, row: 26, confetti: color.confetti)
    }
}

private struct StickerPaper: View {
    let color: StickerColor

    var body: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.45)).padding(.top, 60).padding(.horizontal, 8).rotationEffect(.degrees(1.6), anchor: .topLeading).offset(y: 5).blur(radius: 9)
            Bent().fill(LinearGradient(gradient: color.paper, startPoint: .top, endPoint: .bottom))
            Grain(strength: 0.05).clipShape(Bent())
        }
        .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
    }
}

/// A sticker held by its top, whose foot bends off the wall.
private struct Bent: Shape {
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
