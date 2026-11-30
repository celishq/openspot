import Foundation

struct ThingAction: Equatable, Sendable {
    let name: String
    let title: String
    let detail: String?
    let icon: String?
    let confirm: String?
    let key: ActionKey?
    let leads: Int?
    let after: AfterPress
    private let input: Manifest.Parameter
    private let types: [Subject.ContentType]
    private let takesTitle: Bool
    private let takesCopies: Bool
    private let drop: DropKinds?

    init?(_ action: Manifest.Action, of spot: String) {
        let required = action.inputs.filter(\.isRequired)
        guard let title = action.title, required.count == 1, let input = required.first else { return nil }
        let types = (action.takes ?? Self.types(of: input.type)).filter { Self.type(input.type, takes: $0.kind) }
        guard !types.isEmpty else { return nil }
        self.types = types
        name = action.id
        self.title = title
        detail = spot
        icon = action.icon
        confirm = action.confirm
        key = action.shortcut.flatMap { ActionKey(text: $0) }
        leads = action.leads
        after = action.after
        self.input = input
        takesTitle = input.name != Self.title && action.inputs.contains { $0.name == Self.title }
        takesCopies = action.takesCopies
        drop = nil
    }

    init?(drop kinds: DropKinds, title: String, detail: String?) {
        guard kinds.takesAny, let input = ScriptEntry.drop.inputs.first else { return nil }
        name = ScriptEntry.drop.name
        self.title = title
        self.detail = detail
        icon = nil
        confirm = nil
        key = nil
        leads = nil
        after = .close
        self.input = input
        types = [.file]
        takesTitle = false
        takesCopies = true
        drop = kinds
    }

    var isDrop: Bool {
        drop != nil
    }

    var isPatterned: Bool {
        input.pattern != nil
    }

    func takes(_ type: Subject.ContentType) -> Bool {
        types.contains(where: type.counts(as:))
    }

    func names(_ type: Subject.ContentType) -> Bool {
        types.contains(type)
    }

    func fits(_ value: Subject) -> Bool {
        guard types.contains(where: value.type.counts(as:)), takesCopies || value.isWhole else { return false }
        return drop?.takes(value) ?? (input.fault(in: value.texts) == nil)
    }

    func message(for value: Subject) -> Message {
        let title = takesTitle ? value.title.map { [TextBlock.Field(key: Self.title, value: $0)] } ?? [] : []
        let key = input.type.kind == .attachment ? value.kind.rawValue : input.name
        return Message(name, inputs: value.texts.map { TextBlock.Field(key: key, value: $0) } + title)
    }

    private static let title = "title"

    private static func types(of type: ValueType) -> [Subject.ContentType] {
        switch type.kind {
        case .url: [.link]
        case .text: [.text]
        case .file: [.file]
        default: Subject.ContentType.allCases
        }
    }

    private static func type(_ type: ValueType, takes kind: Subject.Kind) -> Bool {
        if type.kind == .attachment { return !type.isList }
        return switch kind {
        case .url: type == ValueType(.url)
        case .text: type == ValueType(.text)
        case .file: type.kind == .file
        }
    }
}
