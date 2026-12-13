import Foundation

public struct FaultSpot: Equatable, Sendable {
    public static let fileID = "openspot/faults"
    static let fixPart = "fix"
    static let editPart = "edit"

    public let file: URL
    public let name: String
    public let faults: [String]
    let prompt: SpotPrompt

    public init(file: URL, name: String, faults: [String], prompt: SpotPrompt) {
        self.file = file
        self.name = name
        self.faults = faults
        self.prompt = prompt
    }

    func answer(_ arguments: [String], base: [String: String]? = nil) async throws -> HostAnswer {
        switch arguments.first {
        case "show":
            return HostAnswer(frame: sheet)
        case Self.fixPart:
            let toast = try await prompt.copy(prompt.fixing(file, faults: faults), base: base)
            return HostAnswer(frame: "", effects: [.toast(ToastNote(words: toast))])
        case Self.editPart:
            _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/env"), arguments: ["open", "-t", file.path], base: base)
            return HostAnswer(frame: "")
        default:
            throw SpotError.failed(1, "This sheet cannot do that.")
        }
    }

    private var sheet: String {
        [
            RootKey.block([.init(key: "class", value: "gap-section")]),
            TextBlock(fields: [
                .init(key: "field", value: "fault"),
                .init(key: "variant", value: "multiline"),
                .init(key: "class", value: "grow"),
                .init(key: "readonly", value: "true"),
                .init(key: "value", value: ([file.path] + faults).joined(separator: "\n\n"))
            ]),
            TextBlock(fields: [.init(key: "box", value: "buttons"), .init(key: "class", value: "grid grid-cols-2 gap-inner")]),
            TextBlock(fields: [
                .init(key: "button", value: Self.editPart),
                .init(key: "parent", value: "buttons"),
                .init(key: "title", value: "Edit"),
                .init(key: "shortcut", value: "cmd+e")
            ]),
            TextBlock(fields: [
                .init(key: "button", value: Self.fixPart),
                .init(key: "parent", value: "buttons"),
                .init(key: "title", value: "Copy prompt for AI"),
                .init(key: "shortcut", value: "cmd+return"),
                .init(key: "class", value: "bg-accent")
            ])
        ].map(\.text).joined(separator: "\n")
    }
}
