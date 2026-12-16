public enum RequestEnd: Equatable, Sendable {
    case answered(String)
    case closed
    case expired
    case stopped
    case full
}
