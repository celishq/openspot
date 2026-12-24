enum ListSearch: Equatable, Sendable {
    case off
    case local(String, isFinding: Bool = false)
    case script(String, Wait = .over)

    enum Wait: Equatable, Sendable {
        case over
        case answer(narrows: Bool)
        case failed
    }

    init(_ mode: SearchMode, text: String = "") {
        self = switch mode {
        case .off: .off
        case .local: .local(text)
        case .script: .script(text, text.isEmpty ? .over : .answer(narrows: true))
        }
    }

    var mode: SearchMode {
        switch self {
        case .off: .off
        case .local: .local
        case .script: .script
        }
    }

    var text: String {
        switch self {
        case .off: ""
        case .local(let text, _), .script(let text, _): text
        }
    }

    var isFinding: Bool {
        if case .local(_, isFinding: true) = self { true } else { false }
    }

    var wait: Wait {
        if case .script(_, let wait) = self { wait } else { .over }
    }

    func typing(_ text: String, narrows: Bool) -> ListSearch {
        switch self {
        case .off: .off
        case .local: .local(text)
        case .script: .script(text, .answer(narrows: narrows))
        }
    }

    func waiting(_ wait: Wait) -> ListSearch {
        if case .script(let text, _) = self { .script(text, wait) } else { self }
    }

    func differsOnlyInText(from other: ListSearch) -> Bool {
        mode == other.mode && wait == other.wait
    }
}
