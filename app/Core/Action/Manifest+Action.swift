import Foundation

extension Manifest {
    public struct Action: Equatable, Sendable {
        static let table = "actions"
        static let keys: Set<String> = ["title", "detail", "icon", "confirm", "wait", "value", "code"]
        static let appKeys: Set<String> = ["offers", "shortcut", "close", "when"]
        static let attachments = "attachments"
        static let takesKey = "takes"
        static let inputs = "inputs"
        static let outputs = "outputs"
        static let usesKey = "uses"
        static let dryRunKey = "dry-run"
        static let changesKey = "changes"
        static let destructiveKey = "destructive"
        static let timeoutKey = "timeout"
        static let flags: Set<String> = [dryRunKey, changesKey, destructiveKey]

        public let id: String
        public private(set) var title: String?
        public let detail: String?
        public private(set) var icon: String?
        public let confirm: String?
        public let wait: String?
        public let code: String?
        public let dryRun: Bool
        public let inputs: [Parameter]
        public let outputs: [Parameter]
        public let offers: [String]
        public let uses: UseReasons
        public private(set) var value: String?
        public let changes: Bool
        public let isDestructive: Bool
        public let timeout: TimeInterval?
        let takes: [Thing.ContentType]?
        let takenWords: [String]
        public let files: DropKinds?
        private(set) var shortcut: String?
        let close: Bool?
        private(set) var when: String?
        let section: String
        private(set) var appKeys: [String]
        var skipped: [String] = []

        init(id: String, section: String, table: ConfigDocument.Table) throws {
            let fault = { (reason: String) in SpotError.fault("\(Manifest.fileName): \(section) \(reason)") }
            guard Setting.isKey(id) else { throw fault("needs an ID with no space, such as [actions.snooze].") }
            var texts: [String: String] = [:]
            var inputs: [Parameter] = []
            var outputs: [Parameter] = []
            var appValues: [String: [String]] = [:]
            var appOrder: [String] = []
            var takes: [Thing.ContentType]?
            var takenWords: [String]?
            var uses = UseReasons()
            var skipped: [String] = []
            var flags: [String: Bool] = [:]
            var timeout: TimeInterval?
            for key in table.keys {
                let path = Manifest.path(key)
                if path.count == 2, path[0] == Self.inputs || path[0] == Self.outputs, Setting.isKey(path[1]) {
                    let parameter = try Parameter(name: path[1], value: table[key], keys: Parameter.inputKeys, place: "\(section) \(key)")
                    if path[0] == Self.inputs { inputs.append(parameter) } else { outputs.append(parameter) }
                } else if key == Self.takesKey {
                    let words = try Parameter.takes(table[key], fault: fault)
                    let types = words.compactMap(Thing.ContentType.init(rawValue:))
                    takes = types + (words.count == types.count || types.contains(.file) ? [] : [.file])
                    takenWords = words
                } else if key == Self.timeoutKey {
                    guard case .string(let text)? = table[key], let seconds = Manifest.Triggers.age(text), seconds <= Timeout.longest else {
                        throw fault("takes a time of up to 24 hours in timeout, such as \"10m\" or \"24h\".")
                    }
                    timeout = seconds
                } else if Self.flags.contains(key) {
                    guard case .boolean(let isOn)? = table[key] else { throw fault("takes true or false in \(key).") }
                    flags[key] = isOn
                } else if key == Self.usesKey || path.count == 2 && path[0] == Self.usesKey {
                    let pairs: [(String, ConfigDocument.Value)] = switch table[key] {
                    case .table(let table) where path.count == 1: table.sorted { $0.key < $1.key }
                    case let reason? where path.count == 2: [(path[1], reason)]
                    default: throw fault("takes a table of why it needs each use in uses, such as uses = { paste = \"Types the date into your app.\" }.")
                    }
                    for (use, reason) in pairs {
                        try uses.take(use, reason, fault: fault("takes a text for each use in uses, such as uses = { paste = \"Types the date into your app.\" }."))
                    }
                } else if Self.appKeys.contains(key) {
                    appOrder.append(key)
                    switch table[key] {
                    case .string(let text): appValues[key] = [text]
                    case .boolean(let isOn): appValues[key] = [String(isOn)]
                    case .strings(let texts): appValues[key] = texts
                    default: throw fault("takes a text in \(key).")
                    }
                } else if Self.keys.contains(key) {
                    guard case .string(let text)? = table[key] else { throw fault("takes a text in \(key).") }
                    texts[key] = text
                } else {
                    skipped.append("\(section) \(key)")
                }
            }
            for (word, parameters) in [("inputs", inputs), ("outputs", outputs)] {
                let pipes = parameters.filter { $0.type.kind == .pipe }.map(\.name).sorted()
                if pipes.count > 1 { throw fault("has \(pipes.count) pipe \(word): \(pipes.joined(separator: ", ")). An action has one pipe input and one pipe output at most, since each runs on stdin or stdout.") }
            }
            self.id = id
            self.section = section
            title = texts["title"]
            detail = texts["detail"]
            icon = texts["icon"]
            confirm = texts["confirm"]
            wait = texts["wait"]
            code = texts["code"]
            value = texts["value"]
            dryRun = flags[Self.dryRunKey] ?? false
            changes = flags[Self.changesKey] ?? false
            isDestructive = flags[Self.destructiveKey] ?? false
            self.timeout = timeout
            self.inputs = inputs
            self.outputs = outputs
            offers = appValues["offers"] ?? []
            self.uses = uses
            self.takes = takes
            self.takenWords = takenWords ?? []
            files = inputs.contains { $0.type.kind == .file && $0.type.isList || $0.type.kind == .pipe && $0.isRequired } ? DropKinds(takenWords ?? ["*"]) : nil
            shortcut = appValues["shortcut"]?.first
            close = appValues["close"]?.first.flatMap(Bool.init)
            when = appValues["when"]?.first
            appKeys = appOrder.filter { $0 != "close" && $0 != "offers" }
            self.skipped = skipped + (inputs + outputs).flatMap(\.skipped)
        }

        init?(_ kept: KeptAction) {
            guard let action = try? Action(id: kept.id, section: "[[\(KeptAction.table)]]", table: ConfigDocument.Table(Self.table)) else { return nil }
            self = action.taking(kept)
        }

        func taking(_ kept: KeptAction) -> Action {
            var action = self
            if let title = kept.title { action.title = title }
            if let icon = kept.icon { action.icon = icon }
            if let value = kept.value { action.value = value }
            return action
        }

        var withoutAppKeys: Action {
            guard !appKeys.isEmpty else { return self }
            var action = self
            action.skipped += appKeys.map { "\(section) \($0)" }
            action.shortcut = nil
            action.when = nil
            action.appKeys = []
            return action
        }

        var takesTurns: Bool {
            value != nil && confirm == nil && !changes
        }

        public var isChipOnly: Bool {
            offers == [Self.attachments]
        }

        public var after: AfterPress {
            AfterPress(close: close)
        }
    }
}

extension Manifest.Action {
    var check: Manifest.InputCheck {
        Manifest.InputCheck(owner: id, kind: .input, parameters: inputs)
    }

    var pipeInput: Manifest.Parameter? {
        inputs.first { $0.type.kind == .pipe }
    }

    var pipeOutput: Manifest.Parameter? {
        outputs.first { $0.type.kind == .pipe }
    }

    var valueOutputs: [Manifest.Parameter] {
        outputs.filter { $0.type.kind != .pipe }
    }

    func fault(in outputs: [TextBlock.Field]) -> String? {
        if let unknown = outputs.first(where: { output in !valueOutputs.contains { $0.name == output.key } }) {
            return "\(id) answered \(unknown.key) in its out= block, which its outputs do not hold"
        }
        for output in valueOutputs {
            let values = outputs.filter { $0.key == output.name }.map(\.value)
            if values.isEmpty, output.isRequired { return "\(id) answered no \(output.name) in its out= block" }
            if !values.isEmpty, let fault = output.fault(in: values) { return "\(id) answered a wrong \(output.name) in its out= block: \(fault)" }
        }
        return nil
    }
}

extension Manifest.Action {
    public var lacksInput: Bool {
        inputs.contains { $0.isRequired && $0.defaultValue == nil }
    }

    var number: NumberInput? {
        let numbers = inputs.filter { $0.type.kind == .number && !$0.type.isList }
        guard numbers.count == 1 else { return nil }
        return NumberInput(name: numbers[0].name, pattern: numbers[0].pattern, isOnly: inputs.count == 1 && numbers[0].defaultValue == nil, isRequired: numbers[0].isRequired)
    }

    public var textInput: Manifest.Parameter? {
        let texts = inputs.filter { $0.type.kind == .text && !$0.type.isList }
        return texts.first { $0.isRequired } ?? texts.first
    }

    public func itemForm(values: [String: String] = [:], title: String? = nil) -> ItemForm {
        ItemForm(title: title ?? self.title ?? id, fields: inputs.filter { $0.type.kind != .pipe }.map { $0.formField(value: values[$0.name], takes: takenWords) })
    }
}

extension Manifest.Parameter {
    func formField(value: String?, takes: [String]) -> ItemForm.Field {
        let defaultValue = value ?? defaultValue
        let label = title ?? name.prefix(1).uppercased() + name.dropFirst()
        switch type.kind {
        case .bool:
            return ItemForm.Field(name: name, label: label, type: .switch, value: Bool(defaultValue ?? "") == true ? "true" : "false")
        case .choice:
            let options = options.map { SpotPart.Option(id: $0, title: $0) }
            return ItemForm.Field(name: name, label: label, type: .choice, value: defaultValue ?? options.first?.id, options: options)
        case .file:
            return ItemForm.Field(name: name, label: label, type: .file, value: defaultValue, required: isRequired ? true : nil, placeholder: detail, pick: FilePick(takes: takes, isMany: type.isList))
        default:
            return ItemForm.Field(name: name, label: label, value: defaultValue, required: isRequired ? true : nil, placeholder: detail)
        }
    }
}
