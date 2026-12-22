import SwiftUI

/// The type, the ink and the room of a look.
struct Style {
    var width: CGFloat = 264
    var minHeight: CGFloat = 264
    var insets = EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20)
    var titleFont: Font
    var font: Font
    var ink: Color
    var faint: Color
    var tick: Color
    var box = Box.square
    var titleInk: Color?
    var titleAlignment = TextAlignment.leading
    /// The room between the name and the lines.
    var gap: CGFloat = 10
    /// The least height of a line.
    var row: CGFloat = 24
    /// The room over and under the words of a line.
    var pad: CGFloat = 0.5
    /// The height of all but the lines, at most.
    var chrome: CGFloat = 110

    enum Box { case square, ring, disc }

    static func of(_ look: Look, dark: Bool) -> Style {
        switch look {
        case .sticker:
            let ink = Color(red: 0.23, green: 0.18, blue: 0.06)
            return Style(insets: EdgeInsets(top: 26, leading: 20, bottom: 26, trailing: 20), titleFont: .custom("Noteworthy-Bold", size: 17), font: .custom("Noteworthy-Light", size: 15.5), ink: ink, faint: ink.opacity(0.42), tick: ink, row: 26)
        case .openspot:
            let ink = dark ? Color.white : Color(red: 0.11, green: 0.11, blue: 0.11)
            return Style(width: 280, minHeight: 200, insets: EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18), titleFont: .system(size: 11, weight: .semibold), font: .system(size: 13, weight: .medium), ink: ink, faint: ink.opacity(0.5), tick: ink, box: .disc, titleInk: ink.opacity(0.65), gap: 12, row: 24, pad: 4)
        case .macos:
            let ink = Color.primary
            return Style(width: 288, minHeight: 240, insets: EdgeInsets(top: 16, leading: 16, bottom: 14, trailing: 16), titleFont: .system(size: 15, weight: .bold, design: .rounded), font: .system(size: 13), ink: ink, faint: .secondary, tick: .orange, box: .ring, titleInk: .orange, gap: 6, row: 29, pad: 6.5)
        case .calendar:
            let ink = Color(red: 0.12, green: 0.12, blue: 0.13)
            return Style(width: 256, minHeight: 340, insets: EdgeInsets(top: 0, leading: 22, bottom: 26, trailing: 22), titleFont: .custom("Georgia", size: 14), font: .custom("Georgia", size: 14), ink: ink, faint: ink.opacity(0.42), tick: Color(red: 0.8, green: 0.16, blue: 0.13), titleAlignment: .center, gap: 12, row: 24, pad: 3.5, chrome: 200)
        }
    }
}
