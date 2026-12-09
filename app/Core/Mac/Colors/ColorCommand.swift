import Foundation

public enum ColorCommand: NounCommand {
    case pick

    static let noun = CommandNoun("color", group: .mac, verbs: [
        CommandVerb("pick", "", "Prints the colour the person picks.", rule: CallRule(use: .color, used: "picked a colour on the screen", inShow: .waits, flags: .events)) { $0.none ? Self.pick : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        { [pick = context.mac.pickColor] in CommandAnswer(output: await pick?().map { $0.text + "\n" } ?? "") }
    }
}
