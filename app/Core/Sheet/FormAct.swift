public enum FormAct: Hashable, Sendable {
    case choose, tick, select, turn, next, save

    public var words: String {
        switch self {
        case .choose: "Choose"
        case .tick: "Tick"
        case .select: "Select"
        case .turn: "Switch"
        case .next: "Next"
        case .save: "Save"
        }
    }
}
