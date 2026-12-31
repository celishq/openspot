import Foundation

public struct ItemForm: Equatable, Sendable {
    public struct Field: Equatable, Sendable {
        public enum Kind: String, Sendable {
            case text
            case multiline
            case secret
            case choice
            case `switch`
            case slider
            case file
        }

        public let name: String
        public let label: String
        public let type: Kind
        public let value: String?
        public let required: Bool?
        public let placeholder: String?
        public let options: [SpotPart.Option]
        public let picks: Set<String>?
        public let range: ClosedRange<Double>?
        public let isReadOnly: Bool
        public let pick: FilePick?

        public init(
            name: String,
            label: String,
            type: Kind = .text,
            value: String? = nil,
            required: Bool? = nil,
            placeholder: String? = nil,
            options: [SpotPart.Option] = [],
            picks: Set<String>? = nil,
            range: ClosedRange<Double>? = nil,
            isReadOnly: Bool = false,
            pick: FilePick? = nil
        ) {
            self.name = name
            self.label = label
            self.type = type
            self.value = value
            self.required = required
            self.placeholder = placeholder
            self.options = options
            self.picks = picks
            self.range = range
            self.isReadOnly = isReadOnly
            self.pick = pick
        }

        public var isMany: Bool {
            pick?.isMany == true
        }

        public var takesFocus: Bool {
            !isReadOnly && [.text, .secret, .multiline].contains(type)
        }

        public var isStop: Bool {
            takesFocus || type == .choice || type == .switch || type == .file && !isReadOnly
        }
    }

    public let title: String
    public let fields: [Field]
    public let wait: String?
    public let action: String?
    public let save: String?
    public let closes: Bool

    public init(title: String, fields: [Field], wait: String? = nil, action: String? = nil, save: String? = nil, closes: Bool = false) {
        self.title = title
        self.fields = fields
        self.wait = wait
        self.action = action
        self.save = save
        self.closes = closes
    }

    public var isReadOnly: Bool {
        !fields.isEmpty && fields.allSatisfy(\.isReadOnly)
    }

    public var isStacked: Bool {
        fields.allSatisfy { $0.isReadOnly || $0.type == .text || $0.type == .secret }
    }

    public var soleChoice: Field? {
        fields.count == 1 && fields[0].type == .choice ? fields[0] : nil
    }

    public init?(output: Frame) {
        guard output.isForm, let title = output.root?.value(RootKey.title) else { return nil }
        let fields = output.fields.compactMap { $0.kind.formField(of: $0.block) }
        guard fields.count == output.fields.count else { return nil }
        let action = output.root?.value(RootKey.form).flatMap { $0.isEmpty ? nil : $0 }
        let save = action.flatMap { id in output.actions.first { $0.id == id }?.title }
        self.init(title: title, fields: fields, wait: output.root?.value(RootKey.wait), action: action, save: save, closes: action.map(output.closingActions.contains) == true)
    }
}
