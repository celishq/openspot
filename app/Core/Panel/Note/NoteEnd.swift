public enum NoteEnd: Equatable, Sendable {
    case answered(String)
    case shown
    case closed
    case expired
    case stopped
    case full
}
