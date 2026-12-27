import Foundation

public enum FlowMove: Equatable, Sendable {
    case push(spot: String?, route: String?, title: String?, replace: Bool, query: String? = nil)
    case pop(all: Bool)
    case close
    case session(String)
    case query(String)

    init?(_ act: BlockAct?) {
        guard case .commands(let lines)? = act, lines.count == 1, let words = lines.first?.words, words.count > 1, let (verb, rest) = lines[0].verb,
              let call = verb.parse(CallWords(rest: rest, spot: nil, reason: nil, form: verb.shape)) else { return nil }
        switch call {
        case RouteCall.move(let move, _) as RouteCall:
            guard case .push = move else { return nil }
            self = move
        case SessionCall.open(let id) as SessionCall:
            self = .session(id)
        case PanelCall.type(let text, _, true) as PanelCall:
            self = .query(text)
        default:
            return nil
        }
    }
}
