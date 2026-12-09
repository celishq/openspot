import Foundation

protocol NounCommand: Equatable, Sendable {
    func work(in context: CallContext) -> CommandAPI.Work?
    func rule(_ rule: CallRule, spot: String?) -> CallRule
}

extension NounCommand {
    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        rule
    }

    func isSame(as other: any NounCommand) -> Bool {
        other as? Self == self
    }
}
