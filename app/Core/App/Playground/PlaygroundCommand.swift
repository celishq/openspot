import Foundation

public enum PlaygroundCommand: NounCommand {
    case open(String?)

    static let noun = CommandNoun("playground", group: .build, verbs: [
        CommandVerb("open", "[<page>]", "Opens the Playground, where you change a frame of blocks and see what it draws, at a page such as block/text, example/<name> or mine/<name>.", rule: CallRule(inShow: .changes("opens the Playground"))) { words in
            words.rest.count <= 1 ? Self.open(words.rest.first) : nil
        }
    ])
}
