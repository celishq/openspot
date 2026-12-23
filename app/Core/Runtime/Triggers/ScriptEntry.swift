import Foundation

public struct ScriptEntry: Equatable, Sendable {
    private static let text = ValueType(.text)
    private static let alt = Manifest.Parameter(name: "openspot.alt", type: ValueType(.text, isList: true), isRequired: false)
    private static let value = Manifest.Parameter(name: "openspot.value", type: text, isRequired: false)

    public static let show = ScriptEntry(name: "show", inputs: [.init(name: "openspot.event", type: ValueType(.choice), isRequired: false, options: ShowEvent.options)])
    static let press = ScriptEntry(name: "press", inputs: [.init(name: "openspot.item", type: text)])
    static let command = ScriptEntry(name: "command", inputs: [.init(name: "openspot.name", type: text), .init(name: "openspot.text", type: text)])
    static let search = ScriptEntry(name: "search", inputs: [.init(name: "openspot.query", type: text), alt])
    static let every = ScriptEntry(name: "every", inputs: [])
    static let schedule = ScriptEntry(name: "schedule", inputs: [.init(name: "openspot.cron", type: text), .init(name: "openspot.late", type: ValueType(.duration))])
    static let drag = ScriptEntry(name: "drag", inputs: [.init(name: "openspot.item", type: ValueType(.text, isList: true))])
    static let sheetText = ScriptEntry(name: EventName.sheetText, inputs: [value, alt])
    static let sheetMore = ScriptEntry(name: EventName.sheetMore, inputs: [.init(name: "openspot.after", type: text), value])
    static let settingChange = ScriptEntry(name: EventName.settingChange, inputs: [.init(name: "openspot.name", type: text)])
    static let all = [show, press, command, search, every, schedule, drag]

    public let name: String
    let inputs: [Manifest.Parameter]

    static let systemLoad = ScriptEntry(name: EventName.systemLoad, inputs: [.init(name: "openspot.cpu", type: ValueType(.number)), .init(name: "openspot.memory", type: ValueType(.number))])

    private static let channelInputs = [
        Manifest.Parameter(name: "openspot.message", type: text), .init(name: "openspot.channel", type: text), .init(name: "openspot.sent", type: ValueType(.date)),
        .init(name: "openspot.wait", type: ValueType(.date), isRequired: false), .init(name: "openspot.from", type: text, isRequired: false), .init(name: "openspot.subject", type: text, isRequired: false)
    ]
    private static let channels = [
        EventName.channelMessage: ScriptEntry(name: EventName.channelMessage, inputs: [value, .init(name: "openspot.version", type: text)] + channelInputs),
        EventName.channelRemove: ScriptEntry(name: EventName.channelRemove, inputs: channelInputs)
    ]

    static func event(_ name: String) -> ScriptEntry {
        if let channel = channels[name] { return channel }
        return named(name)
    }

    private static func named(_ name: String) -> ScriptEntry {
        name == sheetText.name ? sheetText : name == sheetMore.name ? sheetMore : name == systemLoad.name ? systemLoad : ScriptEntry(name: name, inputs: [value])
    }

    func message(_ values: [String]..., after given: [TextBlock.Field] = [], then carried: [TextBlock.Field] = []) -> Message {
        message(each: values, after: given, then: carried)
    }

    func message(each values: [[String]], after given: [TextBlock.Field] = [], then carried: [TextBlock.Field] = []) -> Message {
        let own = zip(inputs, values).flatMap { input, values in values.map { TextBlock.Field(key: input.name, value: $0) } }
        return Message(name, inputs: given + own + carried)
    }
}
