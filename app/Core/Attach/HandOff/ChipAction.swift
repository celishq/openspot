import Foundation

struct ChipAction: Equatable, Sendable {
    let name: String
    let kind: AttachmentValue.Kind
    let title: String
    let detail: String?
    let icon: String?
    let confirm: String?
    let keepsPanel: Bool
    private let input: Manifest.Parameter
    private let types: [AttachmentValue.ContentType]
    private let takesTitle: Bool
    private let drop: DropKinds?

    init?(_ action: Manifest.Action, of spot: String, takes kind: AttachmentValue.Kind) {
        let required = action.inputs.filter(\.isRequired)
        guard let title = action.title, required.count == 1, let input = required.first, Self.type(input.type, takes: kind) else { return nil }
        let types = (action.takes ?? Self.types(of: input.type)).filter { $0.kind == kind }
        guard !types.isEmpty else { return nil }
        self.types = types
        name = action.id
        self.kind = kind
        self.title = title
        detail = spot
        icon = action.icon
        confirm = action.confirm
        keepsPanel = !action.closes
        self.input = input
        takesTitle = input.name != Self.title && action.inputs.contains { $0.name == Self.title }
        drop = nil
    }

    init?(drop kinds: DropKinds, title: String, detail: String?) {
        guard kinds.takesAny, let input = ScriptEntry.drop.inputs.first else { return nil }
        name = ScriptEntry.drop.name
        kind = .file
        self.title = title
        self.detail = detail
        icon = nil
        confirm = nil
        keepsPanel = false
        self.input = input
        types = [.file]
        takesTitle = false
        drop = kinds
    }

    var isDrop: Bool {
        drop != nil
    }

    var isPatterned: Bool {
        input.pattern != nil
    }

    func fits(_ value: AttachmentValue) -> Bool {
        guard value.kind == kind, types.contains(where: value.type.counts(as:)) else { return false }
        return drop?.takes(value) ?? (input.fault(in: value.texts) == nil)
    }

    func message(for value: AttachmentValue) -> Message {
        let title = takesTitle ? value.title.map { [TextBlock.Field(key: Self.title, value: $0)] } ?? [] : []
        let key = input.type.kind == .attachment ? value.kind.rawValue : input.name
        return Message(name, inputs: value.texts.map { TextBlock.Field(key: key, value: $0) } + title)
    }

    private static let title = "title"

    private static func types(of type: ValueType) -> [AttachmentValue.ContentType] {
        switch type.kind {
        case .url: [.link]
        case .text: [.text]
        case .file: [.file]
        default: AttachmentValue.ContentType.allCases
        }
    }

    private static func type(_ type: ValueType, takes kind: AttachmentValue.Kind) -> Bool {
        if type.kind == .attachment { return !type.isList }
        return switch kind {
        case .url: type == ValueType(.url)
        case .text: type == ValueType(.text)
        case .file: type.kind == .file
        }
    }
}
