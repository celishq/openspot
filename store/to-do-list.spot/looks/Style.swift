import SwiftUI

/// All that sets one look apart: its type, its ink, its room, what it is made of and what it shows beside the to-dos.
struct Style {
    /// What lies under the words, with its shadow.
    var material: AnyView
    /// Whether it is paper, which stays light when the Mac is dark.
    var isPaper = false
    var width: CGFloat = 264
    var minHeight: CGFloat = 264
    var insets = EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20)
    var titleFont: Font
    var font: NSFont
    var ink: Color
    var faint: Color
    var tick: Color
    var box = Box.drawn
    /// The room between the name and the to-dos.
    var gap: CGFloat = 10
    /// The least height of a to-do.
    var row: CGFloat = 24
    /// The room over and under the words of a to-do.
    var pad: CGFloat = 0.5
    /// The height of all but the to-dos, at most.
    var chrome: CGFloat = 110

    var head = Head.name
    /// Whether a meter shows how much is done.
    var hasMeter = false
    /// The ink of + and the trash, when it isn't the one of the name.
    var toolInk: Color?
    /// What a finished list throws, in colors that go with the sheet and are none of its own.
    var confetti: Scraps
    /// How far + and the trash lie from the top right corner.
    var tools = CGSize(width: 6, height: 6)
    /// How strong + and the trash are while the pointer is away.
    var toolRest = 0.4

    enum Box { case drawn, square, disc }
}
