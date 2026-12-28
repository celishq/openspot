public enum AfterPress: String, Sendable {
    case close
    case stay
    case done

    init(close flag: Bool?, act: BlockAct? = nil, else fallback: AfterPress = .close) {
        self = act?.needsPanel == true ? .stay : flag.map { $0 ? .close : .stay } ?? fallback
    }
}
