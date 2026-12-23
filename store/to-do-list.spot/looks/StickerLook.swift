import SwiftUI

extension Style {
    /// A sticker, written by hand.
    @MainActor static func sticker(_ shade: StickerShade) -> Style {
        let ink = shade.ink
        return Style(material: AnyView(StickerPaper(paper: shade.paper).drawn()), isPaper: true, insets: EdgeInsets(top: 26, leading: 20, bottom: 26, trailing: 20), titleFont: .custom("Noteworthy-Bold", size: 17), font: NSFont(name: "Noteworthy-Light", size: 15.5) ?? .systemFont(ofSize: 15), ink: ink, faint: ink.opacity(0.42), tick: ink, row: 26, confetti: Scraps(colors: shade.confetti, finish: .paper))
    }
}

private struct StickerPaper: View {
    let paper: Gradient

    var body: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.45)).padding(.top, 60).padding(.horizontal, 8).rotationEffect(.degrees(1.6), anchor: .topLeading).offset(y: 5).blur(radius: 9)
            Bent().fill(LinearGradient(gradient: paper, startPoint: .top, endPoint: .bottom))
            Grain(strength: 0.05).clipShape(Bent())
        }
        .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
    }
}

/// One color of the sticker: its ink, its paper from the glued top through the face to the lit and bent foot, and its
/// confetti, from across the wheel.
struct StickerShade {
    let ink, top, face, foot: Color
    let confetti: [Int]

    static let all = Shades<StickerShade>(all: [
        .yellow: StickerShade(
            ink: Color(red: 0.23, green: 0.18, blue: 0.06),
            top: Color(red: 0.95, green: 0.82, blue: 0.36), face: Color(red: 1, green: 0.9, blue: 0.49), foot: Color(red: 1, green: 0.94, blue: 0.63),
            confetti: [0x4A7FE0, 0x7C62D6, 0xFF7A66, 0x35B3A4, 0xFFFDF6]
        ),
        .blue: StickerShade(
            ink: Color(red: 0.07, green: 0.17, blue: 0.28),
            top: Color(red: 0.56, green: 0.77, blue: 0.92), face: Color(red: 0.67, green: 0.86, blue: 0.98), foot: Color(red: 0.78, green: 0.92, blue: 1),
            confetti: [0xFF9A4D, 0xFF6F61, 0xF5C542, 0x3A4FA0, 0xFFFDF6]
        ),
        .green: StickerShade(
            ink: Color(red: 0.11, green: 0.21, blue: 0.08),
            top: Color(red: 0.64, green: 0.82, blue: 0.5), face: Color(red: 0.75, green: 0.91, blue: 0.62), foot: Color(red: 0.84, green: 0.96, blue: 0.74),
            confetti: [0xD9488F, 0x8A5BD1, 0xFF8A5C, 0x2F6FB5, 0xFFFDF6]
        ),
        .pink: StickerShade(
            ink: Color(red: 0.3, green: 0.08, blue: 0.15),
            top: Color(red: 0.95, green: 0.62, blue: 0.71), face: Color(red: 1, green: 0.73, blue: 0.81), foot: Color(red: 1, green: 0.83, blue: 0.88),
            confetti: [0x1FA39A, 0x3E6FC4, 0x7DBB5C, 0xF2B632, 0xFFFDF6]
        ),
        .purple: StickerShade(
            ink: Color(red: 0.18, green: 0.11, blue: 0.31),
            top: Color(red: 0.71, green: 0.64, blue: 0.9), face: Color(red: 0.82, green: 0.76, blue: 0.97), foot: Color(red: 0.9, green: 0.86, blue: 1),
            confetti: [0xF2C230, 0x8CC152, 0xFF7F5E, 0x1F9E9A, 0xFFFDF6]
        )
    ])

    var paper: Gradient {
        Gradient(stops: [
            .init(color: top, location: 0), .init(color: face, location: 0.13), .init(color: face, location: 0.7),
            .init(color: foot, location: 0.94), .init(color: top, location: 1.03)
        ])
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
