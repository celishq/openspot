import Foundation

public struct CommandLineCall: Equatable, Sendable {
    public let name: String
    public let rule: CallRule
    let call: any NounCall

    public var value: any Equatable & Sendable {
        call
    }

    public var isFault: Bool {
        call is CallFault
    }

    public static let usage = usage(of: CommandNoun.all)

    static func usage(of nouns: [CommandNoun]) -> String {
        nouns.flatMap { noun in noun.shown.map { (["openspot", noun.name] + $0.words + ($0.form.isEmpty ? [] : [$0.form])).joined(separator: " ") + "\n" } }.joined()
    }

    init(name: String, rule: CallRule = CallRule(), call: any NounCall) {
        self.name = name
        self.rule = rule
        self.call = call
    }

    public init?(arguments: [String], spot: String? = nil, reason: String? = nil, nouns: [CommandNoun] = CommandNoun.all) {
        guard let first = arguments.first, first.hasPrefix("--") || nouns.contains(where: { $0.flags.contains(first) }) || !first.hasPrefix("-") else { return nil }
        let noun = nouns.first { $0.flags.contains(first) }?.name ?? first
        let spot = spot?.isEmpty == true ? nil : spot
        let rest = Array(arguments.dropFirst())
        let unknown = CommandLineCall(name: noun, call: CallFault.unknown(arguments))
        if noun != HelpCall.noun.name, let last = rest.last, HelpCall.noun.flags.contains(last), nouns.contains(where: { $0.name == noun }) {
            self.init(name: HelpCall.noun.name, call: HelpCall.verbs(noun, verb: Array(rest.dropLast())))
            return
        }
        guard let found = nouns.first(where: { $0.name == noun }), let verb = found.verb(of: rest),
              let call = verb.parse(CallWords(rest: Array(rest.dropFirst(verb.words.count)), spot: spot, reason: reason, form: verb.shape))
        else {
            self = unknown
            return
        }
        let name = ([noun] + verb.words).joined(separator: " ")
        guard !(call is CallFault) else {
            self.init(name: name, call: call)
            return
        }
        let rule = call.rule(verb.rule(of: Array(rest.dropFirst(verb.words.count))), spot: spot)
        if reason != nil, let refusal = rule.refusal(of: name) {
            self.init(name: name, call: CallFault.refused(refusal))
            return
        }
        self.init(name: name, rule: rule, call: call)
    }

    static func looseRule(of arguments: [String], spot: String, nouns: [CommandNoun] = CommandNoun.all) -> (name: String, rule: CallRule)? {
        let rest = Array(arguments.dropFirst())
        guard let noun = nouns.first(where: { $0.name == arguments.first }), let verb = noun.verb(of: rest) else { return nil }
        let values = Array(rest.dropFirst(verb.words.count))
        let rule = noun.loose?(verb, values, spot) ?? verb.rule(of: values)
        return (([noun.name] + verb.words).joined(separator: " "), rule)
    }

    static func valuedUse(of arguments: [String]) -> SpotUse? {
        CommandNoun.all.first { $0.name == arguments.first }?.verb(of: Array(arguments.dropFirst()))?.valued?.use
    }

    var use: SpotUseCall? {
        SpotUseCall(name: name, rule: rule)
    }

    public static func == (lhs: CommandLineCall, rhs: CommandLineCall) -> Bool {
        lhs.name == rhs.name && lhs.rule == rhs.rule && lhs.call.isSame(as: rhs.call)
    }
}
