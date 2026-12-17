import Foundation

enum SelectionCall: NounCall {
    case read(String)

    static let noun = CommandNoun("selection", verbs: [
        CommandVerb(
            "read", "<app>",
            rule: ReadSources.selectionRule
        ) { $0.one.map(Self.read) }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .read(let app): ReadSources.work(in: context) { try await $0.selection(of: app, asks: $1) }
        }
    }
}
