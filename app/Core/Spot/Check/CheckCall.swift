import Foundation

enum CheckCall: NounCall {
    case folder(String?, form: PrintForm)
    case sheet
    case spot(String)

    static let noun = CommandNoun("check", verbs: [
        CommandVerb("spots", "[--json] [folder]", rule: CallRule(flags: .startsScripts)) { words in
            words.fit.flatMap { $0.rest.count <= 1 ? Self.folder($0.rest.first, form: $0.form) : nil }
        },
        CommandVerb("sheet", "") { $0.none ? Self.sheet : nil },
        CommandVerb("spot", "<id>") { $0.one.map(Self.spot) }
    ])
}
