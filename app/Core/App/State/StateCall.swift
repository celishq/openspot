import Foundation

enum StateCall: NounCall {
    case forget
    case backup(to: String, keep: Int?)
    case restore(String)
    case backups(in: String, PrintForm)

    static let noun = CommandNoun("state", verbs: [
        CommandVerb("forget", "", rule: onlyYou("forget", act: "forget everything", does: "forgets everything", use: .account, used: "forgot everything")) { $0.none ? Self.forget : nil },
        CommandVerb("backup", "<folder> [--keep <count>]", rule: onlyYou("backup", act: "back up Openspot", does: "writes a backup", use: .app, used: "backed up Openspot")) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            guard let text = fit.value("--keep") else { return Self.backup(to: fit.rest[0], keep: nil) }
            guard let keep = Int(text), keep > 0 else { return nil }
            return Self.backup(to: fit.rest[0], keep: keep)
        },
        CommandVerb("restore", "<backup>", rule: onlyYou("restore", act: "restore a backup", does: "restores a backup", use: .app, used: "restored a backup", flags: .needsApp)) { $0.one.map(Self.restore) },
        CommandVerb("backups", "<folder> [--json]") { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.backups(in: fit.rest[0], fit.form)
        }
    ])

    private static func onlyYou(_ verb: String, act: String, does: String, use: SpotUse, used: String, flags: CallRule.Flags = []) -> CallRule {
        CallRule(use: use, used: used, inShow: .changes(does), flags: flags, onlyPerson: "cannot \(act). Only you can, in Openspot or with `openspot state \(verb)` in Terminal.")
    }
}
