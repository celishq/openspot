import Foundation

enum VersionCall: NounCall {
    case text

    static let noun = CommandNoun("version", flags: ["--version"], verbs: [
        CommandVerb("", "") { $0.none ? Self.text : nil }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        { CommandAnswer(output: (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown") + "\n") }
    }
}
