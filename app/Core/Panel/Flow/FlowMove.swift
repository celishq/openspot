import Foundation

public enum FlowMove: Equatable, Sendable {
    case push(spot: String?, route: String?, title: String?, replace: Bool, query: String? = nil)
    case pop(all: Bool)
    case close
    case session(String)
    case query(String)

    init?(item block: TextBlock) {
        guard case .commands(let lines)? = PeekAct(block: block), lines.count == 1, let words = lines.first?.words, words.count > 1,
              let noun = CommandNoun.all.first(where: { $0.name == words[0] }), let verb = noun.verb(of: Array(words.dropFirst())),
              let call = verb.parse(CallWords(rest: Array(words.dropFirst(1 + verb.words.count)), spot: nil, reason: nil, form: verb.shape)) else { return nil }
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
