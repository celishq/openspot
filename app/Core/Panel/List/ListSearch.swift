enum ListSearch: Equatable, Sendable {
    case off
    case local(String)
    case script(String)

    init(_ mode: ItemSearch, text: String = "") {
        self = switch mode {
        case .off: .off
        case .local: .local(text)
        case .script: .script(text)
        }
    }

    var mode: ItemSearch {
        switch self {
        case .off: .off
        case .local: .local
        case .script: .script
        }
    }

    var text: String {
        switch self {
        case .off: ""
        case .local(let text), .script(let text): text
        }
    }

    func holding(_ text: String) -> ListSearch {
        ListSearch(mode, text: text)
    }
}
