import Foundation

enum SetupCall: NounCall, Equatable {
    case list(PrintForm)
    case use(String, isConfirmed: Bool)
    case new(String, isEmpty: Bool, isConfirmed: Bool)
    case rename(String, String)
    case delete(String)
    case clean(String)
    case share(String, to: String?, without: [String], isDryRun: Bool)

    private static let changes = CallRule.InShow.changes("changes the setup")

    static let noun = CommandNoun("setup", verbs: [
        CommandVerb("list", "[--json]", rule: CallRule(use: .app, used: "read your setups")) { $0.form.map(Self.list) },
        CommandVerb("use", "<name> [--yes]", rule: CallRule(use: .app, used: "switched the setup", inShow: changes)) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.use(fit.rest[0], isConfirmed: fit.has("--yes"))
        },
        CommandVerb("new", "<name> [--empty] [--yes]", rule: CallRule(use: .app, used: "made a setup", inShow: changes)) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.new(fit.rest[0], isEmpty: fit.has("--empty"), isConfirmed: fit.has("--yes"))
        },
        CommandVerb("rename", "<name> <new name>", rule: CallRule(use: .app, used: "renamed a setup", inShow: changes)) { words in
            words.rest.count == 2 ? Self.rename(words.rest[0], words.rest[1]) : nil
        },
        CommandVerb("delete", "<name>", rule: CallRule(use: .app, used: "deleted a setup", inShow: changes)) { $0.one.map(Self.delete) },
        CommandVerb("clean", "<name>", rule: CallRule(use: .app, used: "cleaned a setup", inShow: changes)) { $0.one.map(Self.clean) },
        CommandVerb(
            "share", "<name> [file] [--without <spot>]... [--dry-run]",
            rule: CallRule(use: .app, used: "shared a setup", inShow: .changes("writes a file"), flags: .needsApp, onlyPerson: "cannot share a setup. Only you can, in Setups or with `openspot setup share` in Terminal.")
        ) { words in
            guard let fit = words.fit, (1...2).contains(fit.rest.count) else { return nil }
            return Self.share(fit.rest[0], to: fit.rest.dropFirst().first, without: fit.values("--without"), isDryRun: fit.isDryRun)
        },
    ])

    private struct PrintedSpot: PrintedRecord {
        let id: String
        let title: String
        let icon: String

        var blocks: [[(String, String?)]] {
            [[("item", id), ("title", title), ("icon", icon)]]
        }
    }

    private struct Printed: PrintedRecord {
        let setup: String
        let used: Bool
        let missing: [String]

        var blocks: [[(String, String?)]] {
            [[("item", setup), ("used", used ? "true" : nil)] + missing.map { ("missing", $0) }]
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app) = (context.places, context.app)
        let setups = SetupFolder(places: places)
        return switch self {
        case .list(let form):
            CommandAnswer.work {
                let known = Set(try places.spots.scan().scripts.map(\.id))
                return try form.text(of: setups.scan().items.map { item in
                    Printed(setup: item.name, used: item.isInUse, missing: (try? setups.read(item.name).missing(from: known)) ?? [])
                })
            }
        case .use(let name, let isConfirmed):
            CommandAnswer.work {
                let name = try await Self.switched(in: context, command: isConfirmed ? nil : "use \(name)") { try setups.use(name, installed: $0, core: $1, allow: $2) }
                return "Switched to the setup \(name).\n"
            }
        case .new(let name, let isEmpty, let isConfirmed):
            CommandAnswer.work {
                let name = try await Self.switched(in: context, command: isConfirmed ? nil : "new \(name)\(isEmpty ? " --empty" : "")") { try setups.make(name, isEmpty: isEmpty, installed: $0, core: $1, allow: $2) }
                return "Made the setup \(name), and switched to it.\n"
            }
        case .rename(let old, let new):
            CommandAnswer.work {
                let said = "Renamed the setup \(old) to \(try setups.rename(old, to: new)).\n"
                await app?.configChanged(.app, to: places.config.readKept())
                return said
            }
        case .delete(let name):
            CommandAnswer.work { [trash = context.trash] in
                let said = "Moved the setup \(try setups.delete(name, trash: trash)) to the Trash.\n"
                await app?.configChanged(.app, to: places.config.readKept())
                return said
            }
        case .clean(let name):
            CommandAnswer.work {
                let gone = try setups.clean(name, installed: Set(places.spots.scan().scripts.map(\.id)))
                await app?.spotsChanged()
                return gone.isEmpty ? "No spot of the setup \(name) is missing.\n" : "Removed \(ListFormatter.localizedString(byJoining: gone)) from the setup \(name).\n"
            }
        case .share(let name, let path, let left, let isDryRun):
            if let account = context.account {
                CommandAnswer.work { [folder = context.folder, themes = ThemeFolder(config: places.config, builtIn: context.mac.theme)] in
                    let contents = try OutgoingSetup(name, without: left, in: places, themes: themes)
                    if isDryRun { return try PrintForm.frame.text(of: contents.items.map { PrintedSpot(id: $0.id, title: $0.spot.name, icon: $0.spot.picture) }) }
                    let file = try Self.file(for: contents.name, at: path, in: folder)
                    try await contents.signed(by: account).write(to: file)
                    let names = contents.items.map(\.spot.name)
                    let spots = names.isEmpty ? "" : ", with \(ListFormatter.localizedString(byJoining: names))"
                    return "Shared the setup \(contents.name)\(spots), to \(file.path).\nIt leaves out your settings, secrets and data. Check your own spots for secrets before you send it.\n"
                }
            } else {
                CommandAnswer.notRunning("setup share")
            }
        }
    }

    private static func file(for name: String, at path: String?, in folder: URL) throws -> URL {
        let given = URL(typed: path ?? ".", in: folder)
        var isFolder: ObjCBool = false
        let isThere = FileManager.default.fileExists(atPath: given.path, isDirectory: &isFolder)
        let file = isThere && isFolder.boolValue ? given.appendingPathComponent(name).appendingPathExtension(SetupFile.fileExtension) : given
        guard file.pathExtension == SetupFile.fileExtension else { throw SpotError.failed(1, "A setup's file ends in `.\(SetupFile.fileExtension)`, such as `\(name).\(SetupFile.fileExtension)`.") }
        guard !FileManager.default.fileExists(atPath: file.path) else { throw SpotError.failed(1, "\(file.path) is already there. Give another name, or move it away.") }
        return file
    }

    private static func keepWallpapers(in places: AppPlaces, of app: (any RunningApp)?) async throws {
        guard let app else { return }
        let config = places.config.read()
        if config.keepsWallpapers {
            let shown = await app.wallpapers()
            try places.config.change { $0.setup.keep(shown) }
        } else if !config.setup.wallpapers.isEmpty {
            try places.config.change { $0.setup.wallpapers = [] }
        }
    }

    private static func switched(in context: CallContext, command: String?, _ change: ([Spot], [Spot], (SetupChange) throws -> Void) throws -> SetupChange) async throws -> String {
        let (places, app, caller) = (context.places, context.app, context.spot)
        let open = await app?.prepareSwitch() ?? [:]
        try await keepWallpapers(in: places, of: app)
        let core = try places.spots.scan().scripts.filter(places.spots.isCore)
        let change = try change(places.spots.scanOwn().scripts, core) { change in
            guard let command, let warning = change.warning(of: open, but: caller) else { return }
            throw SpotError.failed(1, "\(warning) Run `openspot setup \(command) --yes` to switch anyway.")
        }
        await app?.take(change, theme: ThemeFolder(config: places.config, builtIn: context.mac.theme).read())
        return change.name
    }
}
