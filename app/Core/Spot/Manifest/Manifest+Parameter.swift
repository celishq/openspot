import Foundation

extension Manifest {
    public struct Parameter: Equatable, Sendable {
        static let inputKeys: Set<String> = ["type", "required", "default", "description", "options", "pattern", "private"]
        static let settingKeys: Set<String> = ["type", "options", "default", "title", "description", "icon", "takes", "pictures", "writes"]

        public let name: String
        public let type: ValueType
        public let isRequired: Bool
        public let defaultValue: String?
        public let title: String?
        public let icon: String?
        public let detail: String?
        public let options: [String]
        public let pattern: AnswerPattern?
        public let writes: Bool
        public var takes: [String] = []
        public private(set) var pictures: String?
        public private(set) var isReadOnly = false
        var skipped: [String] = []

        init(name: String, value: ConfigDocument.Value?, keys: Set<String>, place: String) throws {
            let fault = { (reason: String) in SpotError.fault("\(Manifest.fileName): \(place) \(reason)") }
            var fields: [String: ConfigDocument.Value]
            switch value {
            case .string(let type): fields = ["type": .string(type)]
            case .table(let table): fields = table
            default: throw fault("takes a type, such as \"text\", or a table, such as { type = \"text\" }.")
            }
            let skipped = fields.keys.sorted().filter { !keys.contains($0) }.map { "\(place) \($0)" }
            let text = { (key: String) throws -> String? in
                switch fields[key] {
                case nil: return nil
                case .string(let text): return text
                default: throw fault("takes a text in \(key).")
                }
            }
            guard let typeName = try text("type") else { throw fault("needs a type, such as type = \"text\".") }
            let isSetting = keys == Self.settingKeys
            if !isSetting, typeName == ValueType(.pipe, isList: true).name { throw fault("is a list of pipes. An action takes one stream of bytes in a pipe, so write type = \"pipe\".") }
            guard let type = ValueType(name: typeName), (isSetting ? ValueType.ofSettings : ValueType.ofInputs).contains(type) else {
                throw fault("has an unknown type: \(typeName). Use \(isSetting ? ValueType.settingNames : ValueType.names), or a list such as [text].")
            }
            var isRequired = false
            switch fields["required"] {
            case nil: break
            case .boolean(let flag): isRequired = flag
            default: throw fault("takes true or false in required.")
            }
            var options: [String] = []
            switch fields["options"] {
            case nil: break
            case .strings(let items): options = items
            default: throw fault("takes a list of texts in options, such as options = [\"a\", \"b\"].")
            }
            if type.kind == .choice, options.isEmpty { throw fault("is a choice, so it needs options, such as options = [\"a\", \"b\"].") }
            var defaultValue: String?
            switch fields["default"] {
            case nil: break
            case .string(let text): defaultValue = text
            case .integer(let number): defaultValue = String(number)
            case .number(let number): defaultValue = String(number)
            case .boolean(let flag): defaultValue = String(flag)
            default: throw fault("takes one value in default.")
            }
            if let defaultValue, type.isList || !type.accepts(defaultValue, options: options) {
                throw fault("has a default that is not \(type.isList ? "one value" : type.article): \(defaultValue).")
            }
            var pattern: AnswerPattern?
            if let text = try text("pattern") {
                guard [.url, .text, .number].contains(type.kind), !type.isList else { throw fault("has a pattern, which only a url, a text or a number takes.") }
                guard let parsed = AnswerPattern(text) else { throw fault("has a pattern that is not a regular expression: \(text).") }
                pattern = parsed
            }
            if let value = fields["takes"] {
                guard type.kind == .file else { throw fault("has takes, which only a file takes.") }
                takes = try Self.takes(value, fault: fault)
            }
            switch fields["writes"] {
            case nil: break
            case .boolean(let flag):
                guard type.kind == .file else { throw fault("has writes, which only a file takes.") }
                isReadOnly = !flag
            default: throw fault("takes true or false in writes.")
            }
            switch fields["private"] {
            case nil, .boolean: break
            default: throw fault("takes true or false in private.")
            }
            if let folder = try text("pictures") {
                guard type == ValueType(.choice) else { throw fault("has pictures, which only a choice takes.") }
                guard !folder.isEmpty, SpotPackage.isSafe(entry: folder) else { throw fault("takes a folder of the spot in pictures, such as pictures = \"looks\".") }
                pictures = folder
            }
            self.name = name
            self.type = type
            self.isRequired = isRequired
            self.defaultValue = defaultValue
            self.pattern = pattern
            writes = false
            self.title = try text("title")
            self.icon = try text("icon")
            self.detail = try text("description")
            self.options = options
            self.skipped = skipped
        }

        init(name: String, type: ValueType, isRequired: Bool = true, options: [String] = []) {
            self.name = name
            self.type = type
            self.isRequired = isRequired
            defaultValue = nil
            title = nil
            icon = nil
            detail = nil
            self.options = options
            pattern = nil
            writes = false
        }

        init(files folders: [String]) {
            name = Manifest.filesKey
            type = ValueType(.file, isList: true)
            isRequired = false
            defaultValue = folders.joined(separator: "\n")
            title = "Folders it reads and changes"
            icon = "folder"
            detail = nil
            options = []
            pattern = nil
            writes = true
            takes = ["folder"]
        }

        static func takes(_ value: ConfigDocument.Value?, fault: (String) -> SpotError) throws -> [String] {
            let words: [String] = switch value {
            case .string(let text): [text]
            case .strings(let texts): texts
            default: throw fault("takes a list of types in takes, such as takes = [\"image\"].")
            }
            let endings = words.filter { Thing.ContentType(rawValue: $0) == nil }
            guard !words.isEmpty, endings.allSatisfy({ $0 == "*" || !$0.isEmpty && $0.allSatisfy { $0.isLetter || $0.isNumber } }) else {
                throw fault("has a type in takes that Openspot doesn't know. Use \(Thing.ContentType.allCases.map(\.rawValue).joined(separator: ", ")), a file ending such as png, or *.")
            }
            return words
        }

        static func picture(of option: String, in folder: URL) -> URL {
            folder.appendingPathComponent(option.replacingOccurrences(of: "/", with: "-")).appendingPathExtension("jpg")
        }

        func fault(in values: [String]) -> String? {
            if !type.isList, type.kind != .attachment, values.count > 1 { return "\(name) takes one value, and got \(values.count)" }
            if let wrong = values.first(where: { !type.accepts($0, options: options) }) {
                return "\(name) takes \(type.article), and got \(wrong.isEmpty ? "an empty text" : wrong)"
            }
            guard let pattern, let wrong = values.first(where: { !pattern.matches($0) }) else { return nil }
            return "\(name) takes a value that matches \(pattern.text), and got \(wrong)"
        }
    }
}
