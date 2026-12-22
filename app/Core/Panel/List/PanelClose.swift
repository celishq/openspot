enum PanelClose {
    case atPress
    case atAnswer
    case never

    init(_ after: AfterPress, of spot: Spot?) {
        self = switch after {
        case .stay: .never
        case .close: spot?.takesHandlers == true ? .atAnswer : .atPress
        }
    }
}
