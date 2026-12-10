import Foundation

extension StateCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let app = context.app
        let place = context.request.place
        switch self {
        case .forget:
            guard let app, let account = context.account else { return CommandAnswer.notRunning("state forget") }
            return CommandAnswer.work {
                try await account.unlock(to: "forget everything", or: "Openspot forgets nothing")
                guard await app.end(with: .forget) else { throw SpotError.failed(1, "This copy of Openspot cannot quit by itself, so it forgets nothing.") }
                return ""
            }
        case .backup(let folder, let keep):
            return CommandAnswer.work { [places = context.places] in
                let facts = BackupFacts(
                    made: Date(),
                    version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
                    mac: Host.current().localizedName ?? ""
                )
                let target = Self.url(of: folder, in: place)
                let backup = try AppState(places: places).backup(into: target, facts: facts)
                if let keep { try Backup.keep(keep, in: target, trash: places.trash) }
                return backup.url.path + "\n"
            }
        case .restore(let path):
            guard let app else { return CommandAnswer.notRunning("state restore") }
            return CommandAnswer.work {
                let backup = Backup(url: Self.url(of: path, in: place))
                _ = try backup.facts()
                guard await app.allows("restore a backup") else { throw SpotError.failed(1, "Touch ID didn't pass, so Openspot restores nothing.") }
                guard await app.end(with: .restore(backup)) else { throw SpotError.failed(1, "This copy of Openspot cannot start again by itself, so it restores nothing.") }
                return ""
            }
        case .backups(let folder, let form):
            return CommandAnswer.work {
                try form.text(of: try Backup.list(in: Self.url(of: folder, in: place)).map(BackupItem.init))
            }
        }
    }

    private static func url(of path: String, in place: URL) -> URL {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath, relativeTo: place).standardizedFileURL
    }
}
