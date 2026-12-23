import Foundation

public struct CommandVerb: Sendable {
    public let words: [String]
    public let form: String
    public let rule: CallRule
    let valued: CallRule?
    let slots: [CommandSlot]
    let shape: CommandForm
    let parse: @Sendable (CallWords) -> (any NounCall)?

    init(_ words: String = "", _ form: String = "", rule: CallRule = CallRule(), valued: CallRule? = nil, parse: @escaping @Sendable (CallWords) -> (any NounCall)?) {
        self.words = words.split(separator: " ").map(String.init)
        self.form = form
        self.rule = rule
        self.valued = valued
        slots = CommandSlot.slots(of: form)
        shape = CommandForm(slots)
        self.parse = parse
    }

    var rules: [CallRule] {
        [rule] + (valued.map { [$0] } ?? [])
    }

    func rule(of values: [String]) -> CallRule {
        var rule = values.isEmpty ? rule : valued ?? rule
        if shape.fit(values)?.isDryRun == true { rule.inShow = .free }
        return rule
    }

    var takesDryRun: Bool {
        slots.contains { $0.option == CommandForm.dryRunWord }
    }

    func matches(_ rest: [String]) -> Bool {
        rest.count >= words.count && Array(rest.prefix(words.count)) == words
    }
}
