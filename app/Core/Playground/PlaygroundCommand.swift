import Foundation

public enum PlaygroundCommand: NounCall {
    case open(String?)

    static let noun = CommandNoun("playground", group: .build, verbs: [
        CommandVerb("open", "[<page>]", "Opens the Playground, where you change a frame of blocks and see what it draws, at a page such as block/text, example/<name> or mine/<name>.", rule: CallRule(inShow: .changes("opens the Playground"))) { words in
            words.rest.count <= 1 ? Self.open(words.rest.first) : nil
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .open(let place) = self else { return nil }
        return PlaygroundCalls(app: context.app).open(place)
    }
}
