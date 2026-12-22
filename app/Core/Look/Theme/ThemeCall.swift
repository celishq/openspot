import Foundation

enum ThemeCall: NounCall, Equatable {
    case list(PrintForm)
    case use(String)
    case new
    case duplicate(String?)
    case copy(String)
    case rename(String, String)
    case delete(String)
    case open(String?)
    case edit(spot: String?, picture: String?)
    case reload
    case set([String])

    private static let changes = CallRule.InShow.changes("changes the theme")

    static let noun = CommandNoun("theme", verbs: [
        CommandVerb("list", "[--json]") { $0.form.map(Self.list) },
        CommandVerb("use", "<name>", rule: CallRule(use: .app, used: "switched the theme", inShow: changes)) { $0.one.map(Self.use) },
        CommandVerb("new", "", rule: CallRule(use: .app, used: "made a theme", inShow: changes)) { $0.none ? Self.new : nil },
        CommandVerb("duplicate", "[name]", rule: CallRule(use: .app, used: "made a theme", inShow: changes)) { words in
            words.rest.count < 2 ? Self.duplicate(words.rest.first) : nil
        },
        CommandVerb("rename", "<name> <new name>", rule: CallRule(use: .app, used: "renamed a theme", inShow: changes)) { words in
            words.rest.count == 2 ? Self.rename(words.rest[0], words.rest[1]) : nil
        },
        CommandVerb("delete", "<name>", rule: CallRule(use: .app, used: "deleted a theme", inShow: changes)) { $0.one.map(Self.delete) },
        CommandVerb("open", "[name]", rule: CallRule(use: .app, used: "opened the theme", inShow: .changes("opens a window"))) { words in
            words.rest.count < 2 ? Self.open(words.rest.first) : nil
        },
        CommandVerb("edit", "[--spot <id>] [--picture <file>]", rule: CallRule(use: .app, used: "opened Settings", inShow: .changes("opens Settings"))) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.edit(spot: fit.value("--spot"), picture: fit.value("--picture"))
        },
        CommandVerb("set", "<key> <value> [<key> <value>]...", rule: CallRule(use: .app, used: "changed the theme", inShow: changes)) { words in
            !words.rest.isEmpty && words.rest.count.isMultiple(of: 2) ? Self.set(words.rest) : nil
        },
        CommandVerb("reload", "", rule: CallRule(use: .app, used: "reloaded the theme", inShow: .changes("redraws Openspot"))) { $0.none ? Self.reload : nil }
    ])

    private struct PrintedTheme: PrintedRecord {
        struct Swatch: Encodable {
            let background, ink, accent: String

            init(_ appearance: Theme.Appearance) {
                (background, ink, accent) = (appearance.background.text, appearance.ink.text, appearance.accent.text)
            }

            func fields(_ name: String) -> [(String, String?)] {
                [("\(name).background", background), ("\(name).ink", ink), ("\(name).accent", accent)]
            }
        }

        let theme: String
        let builtin, used: Bool
        let dark, light: Swatch

        var blocks: [[(String, String?)]] {
            [[("item", theme), ("builtin", builtin ? "true" : nil), ("used", used ? "true" : nil)] + dark.fields("dark") + light.fields("light")]
        }
    }

    static func listed(_ themes: ThemeFolder) -> [ListedTheme] {
        let used = themes.readInUse()
        return themes.scan().items.map { item in
            let theme = ThemeFolder.read(builtIn: themes.builtIn, copy: item.file)
            return ListedTheme(name: item.name, isBuiltIn: item.isBuiltIn, isUsed: item.name == used, theme: theme, surfaces: themes.surfaces(of: item))
        }
    }

    static func values(of words: [String]) throws -> [ThemeKey: ConfigDocument.Value] {
        var values: [ThemeKey: ConfigDocument.Value] = [:]
        for index in stride(from: 0, to: words.count - 1, by: 2) {
            let parts = words[index].split(separator: ".", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { throw SpotError.failed(1, "\(words[index]) is not a key of a theme. Name one as dark.ink or look.corner.") }
            let key = ThemeKey(section: parts[0], key: parts[1])
            values[key] = try Theme.value(of: words[index + 1], for: key)
        }
        return values
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let themes = ThemeFolder(config: context.places.config, builtIn: context.mac.theme)
        let app = context.app
        let draw = { @Sendable (line: String) async throws -> String in
            let theme = themes.read()
            guard theme.faults.isEmpty else { throw SpotError.failed(1, ([line] + theme.faults).filter { !$0.isEmpty }.joined(separator: "\n")) }
            await app?.wear(Look(theme: theme, surfaces: themes.readSurfaces()))
            return line.isEmpty ? "" : line + "\n"
        }
        return switch self {
        case .list(let form):
            CommandAnswer.work {
                try form.text(of: Self.listed(themes).map { listed in
                    PrintedTheme(theme: listed.name, builtin: listed.isBuiltIn, used: listed.isUsed, dark: .init(listed.colours.dark), light: .init(listed.colours.light))
                })
            }
        case .use(let name):
            CommandAnswer.work { try await draw("Switched to the theme \(try themes.use(name)).") }
        case .new:
            CommandAnswer.work { try await draw("Made the theme \(try themes.make()), and switched to it.") }
        case .copy(let name):
            CommandAnswer.work { "Made the theme \(try themes.duplicate(name, uses: false)).\n" }
        case .duplicate(let name):
            CommandAnswer.work { try await draw("Made the theme \(try themes.duplicate(name)), and switched to it.") }
        case .rename(let old, let new):
            CommandAnswer.work {
                let name = try themes.rename(old, to: new)
                if themes.readInUse() == name { _ = try? await draw("") }
                return "Renamed the theme \(old) to \(name).\n"
            }
        case .delete(let name):
            CommandAnswer.work { [trash = context.trash] in
                let found = themes.scan().find(name)?.name ?? name
                guard try themes.delete(name, trash: trash) else { return "Moved the theme \(found) to the Trash.\n" }
                return try await draw("Moved the theme \(found) to the Trash, and switched to the theme \(ThemeFolder.builtInName).")
            }
        case .reload:
            CommandAnswer.work { try await draw("") }
        case .set(let words):
            CommandAnswer.work {
                let values = try Self.values(of: words)
                let set = try themes.set(values)
                let names = stride(from: 0, to: words.count, by: 2).map { "\(words[$0]) to \(words[$0 + 1])" }.joined(separator: ", ")
                let line = set.isCopy ? "Made the theme \(set.theme), and set \(names)." : "Set \(names)."
                return try await draw(line)
            }
        case .edit(let spot, let picture):
            Self.edit(spot, picture: picture.map { SpotPath($0, in: context).url }, in: app)
        case .open(let name):
            CommandAnswer.work { [openText = context.mac.openText] in
                guard let openText else { throw SpotError.fault("This Mac has no text editor.") }
                let edited = try themes.edit(name)
                if edited.isCopy { _ = try await draw("") }
                await openText(edited.file)
                return ""
            }
        }
    }

    private static func edit(_ spot: String?, picture: URL?, in app: (any RunningApp)?) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("theme edit") }
        return CommandAnswer.work {
            if let picture, SkinAtlas.readPhoto(picture, pixels: 64) == nil { throw SpotError.failed(1, "Openspot cannot read the picture \(picture.lastPathComponent).") }
            guard await app.editTheme(of: spot, picture: picture) else {
                throw SpotError.failed(1, spot.map { "Openspot has no spot \($0) on its panel." } ?? "Openspot cannot open the theme.")
            }
            return ""
        }
    }
}
