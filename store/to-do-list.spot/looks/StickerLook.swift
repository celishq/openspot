import SwiftUI

extension Style {
    /// A yellow sticker, written by hand.
    @MainActor static let sticker: Style = {
        let ink = Color(red: 0.23, green: 0.18, blue: 0.06)
        return Style(material: AnyView(StickerPaper()), isPaper: true, insets: EdgeInsets(top: 26, leading: 20, bottom: 26, trailing: 20), titleFont: .custom("Noteworthy-Bold", size: 17), font: NSFont(name: "Noteworthy-Light", size: 15.5) ?? .systemFont(ofSize: 15), ink: ink, faint: ink.opacity(0.42), tick: ink, row: 26, confetti: confetti)
    }()

    /// Blue and violet, across the wheel from the yellow of the paper, with coral to warm them.
    private static let confetti = Scraps(colors: [0x4A7FE0, 0x7C62D6, 0xFF7A66, 0x35B3A4, 0xFFFDF6], finish: .paper)
}

private struct StickerPaper: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.45)).padding(.top, 60).padding(.horizontal, 8).rotationEffect(.degrees(1.6), anchor: .topLeading).offset(y: 5).blur(radius: 9)
            Bent().fill(LinearGradient(stops: [
                .init(color: Color(red: 0.95, green: 0.82, blue: 0.36), location: 0),
                .init(color: Color(red: 1, green: 0.89, blue: 0.47), location: 0.13),
                .init(color: Color(red: 1, green: 0.9, blue: 0.5), location: 0.7),
                .init(color: Color(red: 1, green: 0.94, blue: 0.63), location: 0.94),
                .init(color: Color(red: 0.96, green: 0.85, blue: 0.46), location: 1)
            ], startPoint: .top, endPoint: .bottom))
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
