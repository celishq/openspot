import Foundation

enum FrontCall: NounCall {
    case app

    static let noun = CommandNoun("front", verbs: [
        CommandVerb("app", "", rule: ReadSources.rule) { $0.none ? Self.app : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        ReadSources.work(in: context) { sources, _ in await sources.front() }
    }
}
