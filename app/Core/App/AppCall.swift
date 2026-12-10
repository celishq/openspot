import Foundation

enum AppCall: NounCall {
    case status(PrintForm)
    case quit
    case forget
    case backup(to: String, keep: Int?)
    case restore(String)
    case restart
    case settings(at: String?)

    static let noun = CommandNoun("app", group: .app, verbs: [
        CommandVerb("status", "[--json]", "Prints the state of the app as one block: version, panel-key, fix-key, slow, login, link, update, calls and firstLaunch. --json prints it as JSON.", rule: CallRule(flags: .needsApp)) { words in
            words.form.map(Self.status)
        },
        CommandVerb("quit", "", "Ends the running app.", rule: CallRule(use: .app, used: "quit Openspot", inShow: .changes("ends Openspot"))) { $0.none ? Self.quit : nil },
        CommandVerb("forget", "", "Moves the settings, spots, data and caches of Openspot to the Trash, removes its account key and the secrets of its spots from the Keychain, after Touch ID or your password, then quits. The app stays. Only you, in Terminal, and Openspot's own spots can run it.", rule: CallRule(use: .account, used: "forgot everything", inShow: .changes("forgets everything"), onlyPerson: "cannot forget everything. Only you can, with Forget everything or `openspot app forget` in Terminal.")) { $0.none ? Self.forget : nil },
        CommandVerb("backup", "<folder> [--keep <count>]", "Writes a backup of the settings, spots and data of Openspot into the folder, and prints its path. With --keep, it then moves all but the newest backups of the folder to the Trash. It leaves out the secrets, the clipboard history and the logs. Only you, in Terminal, and Openspot's own spots can run it.", rule: CallRule(use: .app, used: "backed up Openspot", inShow: .changes("writes a backup"), onlyPerson: "cannot back up Openspot. Only you can, with Backup or `openspot app backup` in Terminal.")) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            guard let text = fit.value("--keep") else { return Self.backup(to: fit.rest[0], keep: nil) }
            guard let keep = Int(text), keep > 0 else { return nil }
            return Self.backup(to: fit.rest[0], keep: keep)
        },
        CommandVerb("restore", "<backup>", "Replaces the settings, spots and data of Openspot with those of a backup, after Touch ID or your password, then starts again. What it replaces goes to the Trash. Only you, in Terminal, and Openspot's own spots can run it.", rule: CallRule(use: .app, used: "restored a backup", inShow: .changes("restores a backup"), flags: .needsApp, onlyPerson: "cannot restore a backup. Only you can, with Backup or `openspot app restore` in Terminal.")) { $0.one.map(Self.restore) },
        CommandVerb("settings", "[--at <where>]", "Opens the Library at General under Installed, or at a place when one is given: access, access/<id>, spot/<id>, row/<spot>/<key>, keys, look, account, general, context-menu, developer or search/<words>.", rule: CallRule(inShow: .changes("opens a window"), flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.settings(at: fit.value("--at"))
        },
        CommandVerb("restart", "", "Ends the running app and starts it again. A guided grant at a step that needs the start, such as Screen Recording, opens again at that step.", rule: CallRule(use: .app, used: "restarted Openspot", inShow: .changes("restarts Openspot"), flags: .needsApp)) { $0.none ? Self.restart : nil }
    ])
}
