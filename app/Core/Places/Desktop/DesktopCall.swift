import Foundation

enum DesktopCall: NounCall {
    case list(PrintForm)
    case on(String, isInFront: Bool)
    case off(String)

    private static let rule = CallRule(use: .app, used: "changed \(SpotPlace.desktop.change)", inShow: .changes("changes the desktop"))

    static let noun = CommandNoun("desktop", verbs: [
        CommandVerb("list", "[--json]") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list($0.form) : nil }
        },
        CommandVerb("on", "<id> [--front]", rule: rule) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.on(fit.rest[0], isInFront: fit.has("--front"))
        },
        CommandVerb("off", "<id>", rule: rule) { $0.one.map { Self.off($0) } },
    ])

    private struct Listed: PrintedRecord {
        let id: String
        let name: String
        let desktop: Bool
        let front: Bool

        init(_ spot: Spot, choice: DesktopChoice) {
            id = spot.id
            name = spot.name
            desktop = choice.isOn == true
            front = desktop && choice.isInFront
        }

        var blocks: [[(String, String?)]] {
            let detail = front ? "In front of your windows" : desktop ? "On the desktop" : "Off the desktop"
            return [[("item", id), ("title", name), ("detail", detail), ("desktop", String(desktop)), ("front", String(front))]]
        }
    }

    private static func spot(_ id: String, in context: CallContext) throws -> Spot {
        guard let spot = try context.places.spots.scan().scripts.first(where: { $0.id == id }) else {
            throw SpotError.failed(1, "You have no spot `\(id)`. Run `openspot desktop list` to see each one with a card.")
        }
        return spot
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app) = (context.places, context.app)
        return switch self {
        case .list(let form):
            CommandAnswer.work {
                let choices = places.config.read().arrangement
                return try form.text(of: places.spots.scan().scripts.filter { $0.offers(.desktop) }.map { Listed($0, choice: choices.desktop(of: $0.id)) })
            }
        case .on(let id, let isInFront):
            CommandAnswer.work {
                let spot = try Self.spot(id, in: context)
                if let refusal = spot.refusal(of: .desktop) { throw SpotError.failed(1, refusal) }
                let config = try places.config.change { config in
                    config.arrangement.changeDesktop(of: id) { ($0.isOn, $0.isInFront) = (true, isInFront) }
                }
                await app?.configChanged(.spots([id]), to: config)
                return "\(spot.name) is on the desktop, \(isInFront ? "in front of" : "behind") your windows.\n"
            }
        case .off(let id):
            CommandAnswer.work {
                let spot = try Self.spot(id, in: context)
                let config = try places.config.change { $0.arrangement.set(.desktop, isOn: false, of: id) }
                await app?.configChanged(.spots([id]), to: config)
                return "\(spot.name) is off the desktop.\n"
            }
        }
    }
}
