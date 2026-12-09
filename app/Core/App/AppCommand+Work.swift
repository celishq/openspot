import Foundation

extension AppCommand {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let app = context.app
        switch self {
        case .status(let form):
            return status(form, context)
        case .quit:
            guard let app else { return CommandAnswer.notRunning("app quit") }
            return {
                await app.quit()
                return CommandAnswer()
            }
        case .forget:
            guard let app, let account = context.account else { return CommandAnswer.notRunning("app forget") }
            return CommandAnswer.work { [caller = context.caller] in
                try account.admit(caller)
                try await account.unlock(to: "forget everything", or: "Openspot forgets nothing")
                await app.forget()
                return ""
            }
        case .restart:
            guard let app else { return CommandAnswer.notRunning("app restart") }
            return CommandAnswer.work {
                guard await app.restart() else { throw SpotError.failed(1, "This copy of Openspot cannot start again by itself. Quit it, then open it again.") }
                return ""
            }
        case .settings(let place):
            guard let app else { return CommandAnswer.notRunning("app settings") }
            return CommandAnswer.work {
                await app.openSettings(at: place.map { SettingsPlace(place: $0) ?? .general })
                return ""
            }
        }
    }

    private func status(_ form: PrintForm, _ context: CallContext) -> CommandAPI.Work {
        CommandAnswer.work { [mac = context.mac, places = context.places, app = context.app] in
            let config = places.config.read()
            let running = await app?.status()
            let slow = await app?.slowMotion(nil) ?? nil
            return try form.text(of: AppStatus(
                version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
                panelKey: (config.panelKey ?? .standard).text,
                fixKey: (config.fixKey ?? .fix).text,
                slow: slow,
                login: mac.login()?.isOn(),
                link: mac.link()?.isOn,
                update: running?.update,
                calls: running?.calls,
                firstLaunch: running?.isFirstLaunch
            ))
        }
    }
}
