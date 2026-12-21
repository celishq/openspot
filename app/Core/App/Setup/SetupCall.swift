import Foundation

enum SetupCall: NounCall, Equatable {
    case list(PrintForm)
    case use(String, isConfirmed: Bool)
    case new(String, isEmpty: Bool, isConfirmed: Bool)
    case rename(String, String)
    case delete(String)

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
    ])

    private struct Printed: PrintedRecord {
        let setup: String
        let used: Bool
        let missing: [String]

        var blocks: [[(String, String?)]] {
            [[("item", setup), ("used", used ? "true" : nil)] + missing.map { ("missing", $0) }]
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app, caller) = (context.places, context.app, context.spot)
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
                let running = await app?.prepareSwitch() ?? [:]
                let change = try setups.use(name, installed: Self.installed(in: places)) { try Self.allow(isConfirmed ? [] : $0.names(in: running, but: caller), command: "openspot setup use \(name)") }
                await app?.take(change, theme: ThemeFolder(config: places.config, builtIn: context.mac.theme).read())
                return "Switched to the setup \(change.name).\n"
            }
        case .new(let name, let isEmpty, let isConfirmed):
            CommandAnswer.work {
                let running = await app?.prepareSwitch() ?? [:]
                let change = try setups.make(name, isEmpty: isEmpty, installed: Self.installed(in: places)) { try Self.allow(isConfirmed ? [] : $0.names(in: running, but: caller), command: "openspot setup new \(name)\(isEmpty ? " --empty" : "")") }
                await app?.take(change, theme: ThemeFolder(config: places.config, builtIn: context.mac.theme).read())
                return "Made the setup \(change.name), and switched to it.\n"
            }
        case .rename(let old, let new):
            CommandAnswer.work {
                let said = "Renamed the setup \(old) to \(try setups.rename(old, to: new)).\n"
                await app?.configChanged(.value(spot: ReservedSetting.appSpot, caller: nil), to: places.config.readKept())
                return said
            }
        case .delete(let name):
            CommandAnswer.work { [trash = context.trash] in "Moved the setup \(try setups.delete(name, trash: trash)) to the Trash.\n" }
        }
    }

    private static func installed(in places: AppPlaces) throws -> [String] {
        try places.spots.scanOwn().scripts.map(\.id)
    }

    private static func allow(_ names: [String], command: String) throws {
        guard !names.isEmpty else { return }
        throw SpotError.failed(1, "\(ListFormatter.localizedString(byJoining: names)) \(names.count == 1 ? "is" : "are") running, and the switch stops \(names.count == 1 ? "it" : "them"). Run `\(command) --yes` to switch anyway.")
    }
}
