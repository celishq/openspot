import Foundation

enum DisplayCall: NounCall {
    case list(PrintForm)
    case turn(String, on: Bool)

    static let noun = CommandNoun("display", group: .mac, guide: "display", verbs: [
        CommandVerb(
            "list", "[--json]", "Prints each display as a row, with its id, its name and its state, on or off. A display that Openspot turned off stays in the list.",
            rule: CallRule(use: .display, used: "read the displays", flags: .needsApp)
        ) { words in words.form.map(Self.list) },
        CommandVerb(
            "off", "<id>", "Turns a display off, as if its cable were out, until it is turned on or you log out. The last display that is on stays on.",
            rule: CallRule(use: .display, used: "turned a display off", inShow: .changes("turns a display off"), flags: .needsApp)
        ) { words in words.one.map { Self.turn($0, on: false) } },
        CommandVerb(
            "on", "<id>", "Turns on a display that Openspot turned off.",
            rule: CallRule(use: .display, used: "turned a display on", inShow: .changes("turns a display on"), flags: .needsApp)
        ) { words in words.one.map { Self.turn($0, on: true) } }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let mac = context.mac.displays
        let file = context.places.displays
        return switch self {
        case .list(let form): CommandAnswer.work {
            try form.text(of: try await Displays(mac: Mac.part(mac, "display to switch"), file: file).read())
        }
        case .turn(let word, let isOn): CommandAnswer.work {
            guard let id = UInt32(word) else { throw SpotError.fault("No display has the id \(word). Run `openspot display list` for the ids.") }
            let displays = try await Displays(mac: Mac.part(mac, "display to switch"), file: file)
            if isOn { try await displays.turnOn(id) } else { try await displays.turnOff(id) }
            return ""
        }
        }
    }
}
