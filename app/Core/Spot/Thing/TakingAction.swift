import Foundation

struct TakingAction: Equatable, Sendable {
    let name: String
    let title: String
    let detail: String?
    let icon: String?
    let key: ActionKey?
    let source: Manifest.Action
    private let input: Manifest.Parameter
    private let types: [Thing.ContentType]
    let drop: DropKinds?
    let pipesOut: Bool

    init?(_ action: Manifest.Action, of spot: String) {
        let required = action.inputs.filter(\.isRequired)
        guard required.count == 1, let input = required.first else { return nil }
        let types = (action.takes ?? Self.types(of: input.type)).filter { Self.type(input.type, takes: $0.kind) }
        guard !types.isEmpty else { return nil }
        self.types = types
        name = action.id
        title = action.title ?? action.id
        detail = spot
        icon = action.icon
        key = action.shortcut.flatMap { ActionKey(text: $0) }
        source = action
        self.input = input
        drop = action.files
        pipesOut = action.pipeOutput != nil
    }

    var takesPipe: Bool {
        input.type.kind == .pipe
    }

    var isPatterned: Bool {
        input.pattern != nil
    }

    func takes(_ type: Thing.ContentType) -> Bool {
        types.contains(where: type.counts(as:))
    }

    func names(_ type: Thing.ContentType) -> Bool {
        types.contains(type)
    }

    func fits(_ value: Thing) -> Bool {
        guard types.contains(where: value.type.counts(as:)) else { return false }
        guard takesPipe else { return drop?.takes(value) ?? (input.fault(in: value.texts) == nil) }
        guard value.texts.count == 1 else { return false }
        guard case .files(let files) = value.payload else { return true }
        return files.kind(of: files.paths[0]) != .folder && drop?.takes(value) != false
    }

    func message(for value: Thing) -> Message {
        let source = [(Self.title, value.title), (Self.site, value.page.site), (Self.description, value.page.description), (Self.app, value.app)].compactMap { key, text in text.map { TextBlock.Field(key: key, value: $0) } }
        guard !takesPipe else { return Message(name, inputs: source) }
        let key = input.type.kind == .attachment ? "\(input.name).\(value.kind.rawValue)" : input.name
        return Message(name, inputs: value.texts.map { TextBlock.Field(key: key, value: $0) } + source)
    }

    private static let title = "openspot.title"
    private static let site = "openspot.site"
    private static let description = "openspot.description"
    private static let app = "openspot.app"

    private static func types(of type: ValueType) -> [Thing.ContentType] {
        switch type.kind {
        case .url: [.link]
        case .text: [.text]
        case .file: [.file]
        default: Thing.ContentType.allCases
        }
    }

    private static func type(_ type: ValueType, takes kind: Thing.Kind) -> Bool {
        if type.kind == .attachment || type.kind == .pipe { return !type.isList }
        return switch kind {
        case .url: type == ValueType(.url)
        case .text: type == ValueType(.text)
        case .file: type.kind == .file
        }
    }
}
