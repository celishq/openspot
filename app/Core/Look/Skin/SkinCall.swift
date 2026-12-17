import Foundation

enum SkinCall: NounCall, Equatable {
    case use(String, spot: String?)
    case off(spot: String?)
    case follow(String)
    case edit(String)
    case show
    case open(String?)

    private static let changes = CallRule.InShow.changes("changes the skin")

    static let noun = CommandNoun("skin", group: .app, verbs: [
        CommandVerb("use", "<folder> [--spot <id>]", "Draws the surfaces of Openspot with the skin of a folder, which holds a skin.toml and its picture. With --spot and a look of the looks folder, only the card of that spot wears the look.", rule: CallRule(use: .app, used: "changed the skin", inShow: changes)) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.use(fit.rest[0], spot: fit.value("--spot"))
        },
        CommandVerb("off", "[--spot <id>]", "Takes the skin off, so Openspot draws its glass. With --spot, the card of that spot wears no look, only the skin.", rule: CallRule(use: .app, used: "took the skin off", inShow: changes)) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.off(spot: fit.value("--spot"))
        },
        CommandVerb("follow", "<id>", "Gives a spot the look of all spots again, after use or off with --spot.", rule: CallRule(use: .app, used: "changed the skin", inShow: changes)) { words in
            words.rest.count == 1 ? Self.follow(words.rest[0]) : nil
        },
        CommandVerb("edit", "<id>", "Opens Settings › Appearance at the look of that spot.", rule: CallRule(use: .app, used: "opened Settings", inShow: .changes("opens Settings"))) { words in
            words.rest.count == 1 ? Self.edit(words.rest[0]) : nil
        },
        CommandVerb("show", "", "Prints the folder of the skin in use, or nothing.") { $0.none ? Self.show : nil },
        CommandVerb("open", "[<picture>]", "Opens Settings › Appearance, and makes a look of a picture.", rule: CallRule(use: .app, used: "opened Settings", inShow: .changes("opens Settings"))) { words in
            words.rest.count <= 1 ? Self.open(words.rest.first) : nil
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let config = context.places.config
        let app = context.app
        return switch self {
        case .use(let path, let spot):
            CommandAnswer.work { [folder = SpotPath(path, in: context).url, looks = context.places.looks] in
                let skin = try Skin(folder: folder)
                if let picture = skin.picture, SkinAtlas.readPhoto(picture, pixels: 64) == nil { throw SpotError.failed(1, "Openspot cannot read the picture \(picture.lastPathComponent).") }
                guard let spot else {
                    _ = try config.change { $0.set(skin: folder.path) }
                    await app?.wear(skin)
                    await app?.wear(spots: Skin.readCardLooks(of: skin, in: looks))
                    return "Openspot wears the skin \(skin.name).\n"
                }
                guard skin.isLook, folder.deletingLastPathComponent().standardizedFileURL == looks.standardizedFileURL else {
                    throw SpotError.failed(1, "A spot wears a look of \(looks.path), a folder named <name>.look.")
                }
                try await Self.dress(spot, in: config, looks: looks, app: app) { $0.cardLooks[spot] = .worn(skin.name) }
                return "The spot \(spot) wears the look \(skin.name).\n"
            }
        case .off(let spot):
            CommandAnswer.work { [looks = context.places.looks] in
                guard let spot else {
                    _ = try config.change { $0.set(skin: nil) }
                    await app?.wear(nil)
                    await app?.wear(spots: [:])
                    return "Took the skin off.\n"
                }
                try await Self.dress(spot, in: config, looks: looks, app: app) { $0.cardLooks[spot] = .plain }
                return "The spot \(spot) wears no look.\n"
            }
        case .follow(let spot):
            CommandAnswer.work { [looks = context.places.looks] in
                try await Self.dress(spot, in: config, looks: looks, app: app) { $0.cardLooks[spot] = nil }
                return "The spot \(spot) wears the look of all spots.\n"
            }
        case .show:
            CommandAnswer.work { config.read().skin.map { $0 + "\n" } ?? "" }
        case .edit(let spot):
            Self.edit(spot, in: app)
        case .open(let path):
            Self.open(path.map { SpotPath($0, in: context).url }, in: app)
        }
    }

    private static func dress(_ spot: String, in config: ConfigFile, looks: URL, app: (any RunningApp)?, change: (inout Skin) -> Void) async throws {
        guard LookTarget.holds(spot) else { throw SpotError.failed(1, "Openspot has no spot \(spot).") }
        guard var panel = Skin.worn(in: config.read()) else {
            throw SpotError.failed(1, "Openspot wears no skin. Run openspot skin use <folder> first.")
        }
        change(&panel)
        try panel.write()
        await app?.wear(spots: Skin.readCardLooks(of: panel, in: looks))
    }

    private static func edit(_ spot: String, in app: (any RunningApp)?) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("skin edit") }
        return CommandAnswer.work {
            guard await app.editSkin(of: spot) else { throw SpotError.failed(1, "Openspot has no spot \(spot) on its panel.") }
            return ""
        }
    }

    private static func open(_ picture: URL?, in app: (any RunningApp)?) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("skin open") }
        return CommandAnswer.work {
            guard await app.openSkins(picture) else {
                throw SpotError.failed(1, "Openspot cannot read the picture \(picture?.lastPathComponent ?? "").")
            }
            return ""
        }
    }
}
