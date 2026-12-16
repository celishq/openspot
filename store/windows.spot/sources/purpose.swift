import CoreGraphics

/// What the board is open for.
enum Purpose {
    /// To place the front window. `before` is the frame that ⌘Z puts back.
    case place(before: CGRect?)
    /// To choose the area of a zone, which moves no window.
    case choose(Zone)
}
