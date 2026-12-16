import Foundation

enum PowerCall: NounCall {
    case lidClosed
    case readings(PrintForm)

    static let noun = CommandNoun("power", verbs: [
        CommandVerb("lid-closed", "", rule: CallRule(use: .power, used: "kept the Mac awake with the lid closed", inShow: .changes("keeps the Mac awake"), flags: .needsApp, needs: [.helper])) { $0.none ? Self.lidClosed : nil },
        CommandVerb("readings", "[--json]", rule: CallRule(flags: .needsApp)) { words in
            words.form.map(Self.readings)
        }
    ])
}
