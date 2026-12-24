public enum AfterPress: String, Sendable {
    case close
    case stay

    init(close flag: Bool?, act: PeekAct? = nil, else fallback: AfterPress = .close) {
        self = act?.needsPanel == true ? .stay : flag.map { $0 ? .close : .stay } ?? fallback
    }
}
