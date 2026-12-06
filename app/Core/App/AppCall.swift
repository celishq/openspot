import Foundation

enum AppCall: NounCall {
    case status(PrintForm)
    case quit
    case quitApp(String)
    case trash([String])
    case forget
    case restart
    case settings(at: String?)

    static let noun = CommandNoun("app", group: .app, verbs: [
        CommandVerb("status", "[--json]", "Prints the state of the app as one block: version, panel-key, fix-key, slow, login, link, update, calls and firstLaunch. --json prints it as JSON.", rule: CallRule(flags: .needsApp)) { words in
            words.form.map(Self.status)
        },
        CommandVerb("quit", "[<app>]", "Ends the running app, or with the path of another app asks that app to quit, as its own Quit does, and waits until it ends. Only Openspot's own spots can quit another app.", rule: CallRule(use: .app, used: "quit Openspot", inShow: .changes("ends Openspot"))) { words in
            words.none ? Self.quit : words.one.map(Self.quitApp)
        },
        CommandVerb("trash", "<path>...", "Moves each file or folder to the Trash, where Put Back returns it. Only Openspot's own spots can run it.", rule: CallRule(use: .app, used: "moved files to the Trash", inShow: .changes("moves files to the Trash"), onlyPerson: "cannot move files to the Trash. Only Openspot's own spots and you can.")) { words in
            guard let fit = words.fit, !fit.rest.isEmpty else { return nil }
            return Self.trash(fit.rest)
        },
        CommandVerb("forget", "", "Moves the settings, spots, data and caches of Openspot to the Trash, removes its account key and the secrets of its spots from the Keychain, after Touch ID or your password, then quits. The app stays. Only Openspot's own spots can run it.", rule: CallRule(use: .account, used: "forgot everything", inShow: .changes("forgets everything"), flags: .reachesKey)) { $0.none ? Self.forget : nil },
        CommandVerb("settings", "[--at <where>]", "Opens the Settings window, at a place when one is given: access, access/<id>, spot/<id>, row/<spot>/<key>, keys, look, account, general, context-menu, developer or search/<words>.", rule: CallRule(inShow: .changes("opens a window"), flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.settings(at: fit.value("--at"))
        },
        CommandVerb("restart", "", "Ends the running app and starts it again. A guided grant at a step that needs the start, such as Screen Recording, opens again at that step.", rule: CallRule(use: .app, used: "restarted Openspot", inShow: .changes("restarts Openspot"), flags: .needsApp)) { $0.none ? Self.restart : nil }
    ])

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        guard case .quitApp = self else { return rule }
        return CallRule(use: .app, used: "quit an app", inShow: .changes("quits an app"), onlyPerson: "cannot quit another app. Only Openspot's own spots and you can.")
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let calls = AppCalls(mac: context.mac, places: context.places, app: context.app)
        return switch self {
        case .status(let form): calls.status(form)
        case .quit: calls.quit()
        case .quitApp(let other): calls.quit(other)
        case .trash(let paths): calls.trash(paths)
        case .forget: calls.forget(account: context.account, caller: context.caller)
        case .restart: calls.restart()
        case .settings(let place): calls.settings(at: place)
        }
    }
}
