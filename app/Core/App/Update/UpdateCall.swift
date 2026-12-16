import Foundation

enum UpdateCall: NounCall {
    case check
    case install

    static let noun = CommandNoun("update", verbs: [
        CommandVerb("check", "", rule: CallRule(use: .app, used: "checked for an update", inShow: .changes("opens a window"), flags: .needsApp)) { $0.none ? Self.check : nil },
        CommandVerb("install", "", rule: CallRule(use: .app, used: "installed an update", inShow: .changes("restarts Openspot"), flags: .needsApp)) { $0.none ? Self.install : nil }
    ])
}
