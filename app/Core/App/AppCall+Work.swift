import Foundation

extension AppCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let app = context.app
        switch self {
        case .status(let form):
            return status(form, context)
        case .list(let id, let form):
            return CommandAnswer.work { [mac = context.mac.apps] in
                try form.text(of: try await Mac.part(mac, "apps").list().filter { id == nil || $0.id == id })
            }
        case .quit:
            guard let app else { return CommandAnswer.notRunning("app quit") }
            return {
                await app.quit()
                return CommandAnswer()
            }
        case .quitApp(let id):
            return CommandAnswer.work { [mac = context.mac.apps] in
                try await Mac.part(mac, "apps").quit(id)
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
                macos: Machine.macOS,
                model: Machine.model,
                panelKey: (config.panelKey ?? .standard).text,
                fixKey: (config.fixKey ?? .fix).text,
                slow: slow,
                login: mac.login()?.isOn(),
                link: mac.link()?.isOn,
                update: await app?.update?.version,
                calls: running?.calls,
                firstLaunch: running?.isFirstLaunch
            ))
        }
    }
}
