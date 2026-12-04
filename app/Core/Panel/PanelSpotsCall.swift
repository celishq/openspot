import Foundation

enum PanelSpotsCall: NounCall {
    case edit
    case list(PrintForm)
    case pin(String)
    case top(String)

    static let verbs = [
        CommandVerb("edit", "", "Opens Arrange, where you pin your spots to the panel and take them off.", rule: CallRule(inShow: .changes("opens the panel"))) { $0.none ? Self.edit : nil },
        CommandVerb("list", "[--json]", "Prints an item, an item=<id> block, for each of your spots, the ones off the panel first, each with panel=true or panel=false.") { words in
            words.fit.flatMap { $0.rest.isEmpty ? Self.list($0.form) : nil }
        },
        CommandVerb("pin", "<id>", "Puts a spot of yours that is off the panel in the first free slot of the panel.", rule: CallRule(inShow: .changes("changes the panel"))) { $0.one.map(Self.pin) },
        CommandVerb("top", "<id>", "Puts a spot of yours at the top of the panel, and the other spots move along after it, as a drop in Arrange does. The ones that no longer fit go off the panel.", rule: CallRule(inShow: .changes("changes the panel"))) { $0.one.map(Self.top) },
    ]

    private struct Listed: PrintedRecord {
        let id: String
        let name: String
        let icon: String
        let panel: Bool

        var blocks: [[(String, String?)]] {
            [[("item", id), ("title", name), ("icon", icon), ("detail", panel ? "On the panel" : "Off the panel"), ("panel", String(panel))]]
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .edit:
            return SpotCalls(context).arrange()
        case .list(let form):
            guard let app = context.app else { return CommandAnswer.notRunning("panel list") }
            return CommandAnswer.work {
                try form.text(of: await app.panelSpots().map { Listed(id: $0.id, name: $0.name, icon: $0.icon, panel: $0.isOnPanel) })
            }
        case .pin(let id):
            guard let app = context.app else { return CommandAnswer.notRunning("panel pin") }
            return CommandAnswer.work {
                let name = await app.panelSpots().first { $0.id == id }?.name ?? id
                switch await app.pin(id) {
                case .pinned: return "\(name) is on the panel.\n"
                case .onPanel: throw SpotError.failed(1, "\(name) is on the panel already.")
                case .full: throw SpotError.failed(1, "The panel has no free slot for \(name). Take a spot off it in Arrange first.")
                case .unknown: throw SpotError.failed(1, "You have no spot `\(id)` to pin. Run `openspot panel list` to see each one.")
                }
            }
        case .top(let id):
            guard let app = context.app else { return CommandAnswer.notRunning("panel top") }
            return CommandAnswer.work {
                await app.spotsChanged()
                let name = await app.panelSpots().first { $0.id == id }?.name ?? id
                switch await app.putOnTop(id) {
                case .placed(let off) where off.isEmpty: return "\(name) is at the top of the panel.\n"
                case .placed(let off): return "\(name) is at the top of the panel. Moved \(off.joined(separator: ", ")) off the panel.\n"
                case .tooLarge: throw SpotError.failed(1, "\(name) is larger than the panel.")
                case .unknown: throw SpotError.failed(1, "You have no spot `\(id)` to put on top. Run `openspot panel list` to see each one.")
                }
            }
        }
    }
}
