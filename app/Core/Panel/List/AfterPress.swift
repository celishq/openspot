public enum AfterPress: String, Sendable {
    case close
    case stay

    init(close flag: Bool?, else fallback: AfterPress = .close) {
        self = flag.map { $0 ? .close : .stay } ?? fallback
    }
}
