import SwiftUI

/// All that sets one look apart: its type, its ink, its room, what it is made of and what it shows beside the lines.
struct Style {
    /// What lies under the words, with its shadow.
    var material: AnyView
    /// Whether it is paper, which stays light when the Mac is dark.
    var isPaper = false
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

    /// What stands over the name, from the day the sheet was made.
    var top: ((Date) -> AnyView)?
    /// Whether the weekday alone names a sheet, since the look shows the day and the month already.
    var isNamedByWeekday = false
    var count = Count.none
    /// Whether a rule lies between the lines.
    var isRuled = false
    /// The ink of + and the trash, when it isn't the one of the name.
    var toolInk: Color?
    /// How strong + and the trash are while the pointer is away.
    var toolRest = 0.4

    enum Box { case square, ring, disc }

    /// How a look says what is done: not at all, on a meter, or by the number of lines left.
    enum Count { case none, meter, left }
}
