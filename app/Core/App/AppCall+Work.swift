import Foundation

extension AppCall {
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
            return CommandAnswer.work {
                try await account.unlock(to: "forget everything", or: "Openspot forgets nothing")
                guard await app.end(with: .forget) else { throw SpotError.failed(1, "This copy of Openspot cannot quit by itself, so it forgets nothing.") }
                return ""
            }
        case .backup(let folder, let keep):
            return CommandAnswer.work { [places = context.places, place = context.request.place] in
                let facts = BackupFacts(
                    made: Date(),
                    version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
                    mac: Host.current().localizedName ?? ""
                )
                let target = Self.url(of: folder, in: place)
                let backup = try Backup.make(of: places.configFolder, in: target, facts: facts)
                if let keep { try Backup.keep(keep, in: target, trash: places.trash) }
                return backup.url.path + "\n"
            }
        case .restore(let path):
            guard let app else { return CommandAnswer.notRunning("app restore") }
            return CommandAnswer.work { [place = context.request.place] in
                let backup = Backup(url: Self.url(of: path, in: place))
                _ = try backup.facts()
                guard await app.allows("restore a backup") else { throw SpotError.failed(1, "Touch ID didn't pass, so Openspot restores nothing.") }
                guard await app.end(with: .restore(backup)) else { throw SpotError.failed(1, "This copy of Openspot cannot start again by itself, so it restores nothing.") }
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

    private static func url(of path: String, in place: URL) -> URL {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath, relativeTo: place).standardizedFileURL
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
