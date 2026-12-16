import SwiftUI

/// The look of a sheet of Openspot, in points: its width, corner, paddings and the strength of its fills.
enum Look {
    static let width: CGFloat = 289
    static let corner: CGFloat = 26
    static let padding: CGFloat = 13
    static let gap: CGFloat = 12
    static let head: CGFloat = 36
    static let pill: CGFloat = 22
    static let margin: CGFloat = 40
    static let row: CGFloat = 16
    static let rowGap: CGFloat = 8
    static let cellGap: CGFloat = 4
    static let cellCorner: CGFloat = 10
    static let move = Animation.easeOut(duration: 0.14)

    static func track(_ scheme: ColorScheme) -> Color { scheme == .dark ? .white.opacity(0.2) : .black.opacity(0.12) }

    static func sheet(_ room: CGSize) -> CGFloat { padding * 2 + head + gap + room.height + gap + row * 2 + rowGap }
}
