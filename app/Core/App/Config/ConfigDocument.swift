import Foundation

public struct ConfigDocument: Equatable, Sendable {
    public enum Value: Equatable, Sendable {
        case string(String)
        case integer(Int)
        case number(Double)
        case boolean(Bool)
        case strings([String])
        case table([String: Value])

        var text: String {
            switch self {
            case .string(let text): Self.quoted(text)
            case .integer(let number): String(number)
            case .number(let number): String(number)
            case .boolean(let isOn): String(isOn)
            case .strings(let items): "[\(items.map(Self.quoted).joined(separator: ", "))]"
            case .table(let pairs): "{ \(pairs.sorted { $0.key < $1.key }.map { "\($0.key) = \($0.value.text)" }.joined(separator: ", ")) }"
            }
        }

        var word: String {
            if case .string(let word) = self { word } else { text }
        }

        func joined(with unread: Value) -> Value {
            guard case .table(let own) = self, case .table(let rest) = unread else { return self }
            return .table(own.merging(rest) { own, _ in own })
        }

        private static func quoted(_ text: String) -> String {
            let escapes: [Unicode.Scalar: String] = ["\\": "\\\\", "\"": "\\\"", "\n": "\\n", "\t": "\\t"]
            return "\"\(text.unicodeScalars.map { escapes[$0] ?? String($0) }.joined())\""
        }
    }

    public struct Table: Equatable, Sendable {
        public let name: String
        public private(set) var keys: [String] = []
        private var values: [String: Value] = [:]

        public init(_ name: String, _ fields: [(String, Value?)] = []) {
            self.name = name
            for (key, value) in fields {
                if let value { self[key] = value }
            }
        }

        public subscript(key: String) -> Value? {
            get { values[key] }
            set {
                if values[key] == nil, newValue != nil { keys.append(key) }
                if newValue == nil { keys.removeAll { $0 == key } }
                values[key] = newValue
            }
        }

        func text(opening: String) -> String {
            ([opening] + keys.map { "\($0) = \(values[$0]!.text)" }).joined(separator: "\n")
        }
    }

    public private(set) var head: [String] = []
    public private(set) var values: [String: Value] = [:]
    public private(set) var keys: [String] = []
    public internal(set) var sections: [Table] = []
    public var tables: [Table] = []

    public init() {}

    public init(text: String) throws {
        var isInSection = false
        for (index, scalars) in text.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let raw = String(scalars)
            let line = raw.trimmingCharacters(in: .whitespaces)
            let fault = { (reason: String) in SpotError.fault("line \(index + 1): \(reason)") }
            if line.hasPrefix("[[") {
                guard let end = line.range(of: "]]") else { throw fault("expected a table such as [[commands]]") }
                tables.append(Table(String(line[line.index(line.startIndex, offsetBy: 2)..<end.lowerBound])))
                isInSection = false
                continue
            }
            if line.hasPrefix("[") {
                guard let end = line.firstIndex(of: "]"), Self.isEnd(line[line.index(after: end)...].unicodeScalars) else {
                    throw fault("expected a section such as [dark]")
                }
                let name = String(line[line.index(after: line.startIndex)..<end]).trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { throw fault("expected a section such as [dark]") }
                guard !sections.contains(where: { $0.name == name }) else { throw fault("[\(name)] is set twice") }
                sections.append(Table(name))
                isInSection = true
                continue
            }
            if tables.isEmpty, sections.isEmpty { head.append(raw) }
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let equals = line.unicodeScalars.firstIndex(of: "=") else { throw fault("expected a key and a value") }
            let key = String(line.unicodeScalars[..<equals]).trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty, !key.contains(" ") || key.count > 1 && key.hasPrefix("\"") && key.hasSuffix("\"") else { throw fault("expected a key and a value") }
            guard let value = Self.value(line.unicodeScalars[line.unicodeScalars.index(after: equals)...]) else { throw fault("\(key) has a value that cannot be read") }
            if isInSection {
                guard sections[sections.count - 1][key] == nil else { throw fault("\(key) is set twice") }
                sections[sections.count - 1][key] = value
            } else if tables.isEmpty {
                guard values[key] == nil else { throw fault("\(key) is set twice") }
                values[key] = value
                keys.append(key)
            } else {
                guard tables[tables.count - 1][key] == nil else { throw fault("\(key) is set twice") }
                tables[tables.count - 1][key] = value
            }
        }
        while head.last?.trimmingCharacters(in: .whitespaces) == "" { head.removeLast() }
    }

    public func tables(named name: String) -> [Table] {
        tables.filter { $0.name == name }
    }

    public mutating func set(_ key: String, to value: Value) {
        let line = "\(key) = \(value.text)"
        if let index = head.firstIndex(where: { $0.split(separator: "=", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces) == key }) {
            head[index] = line
        } else {
            head.append(line)
        }
        if values[key] == nil { keys.append(key) }
        values[key] = value
    }

    mutating func change(section name: String, _ work: (inout Table) -> Void) {
        let place = sections.firstIndex { $0.name == name }
        var table = place.map { sections.remove(at: $0) } ?? Table(name)
        work(&table)
        if !table.keys.isEmpty { sections.insert(table, at: place ?? sections.endIndex) }
    }

    mutating func keep(_ value: Value?, as key: String, replacing isOwn: (Value) -> Bool) {
        if let value {
            if values[key] != value { set(key, to: value) }
        } else if values[key].map(isOwn) == true {
            remove(key)
        }
    }

    public mutating func remove(_ key: String) {
        guard values[key] != nil else { return }
        head.removeAll { $0.split(separator: "=", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces) == key }
        keys.removeAll { $0 == key }
        values[key] = nil
    }

    public var text: String {
        let parts = (head.isEmpty ? [] : [head.joined(separator: "\n")]) + sections.map { $0.text(opening: "[\($0.name)]") }
            + tables.map { $0.text(opening: "[[\($0.name)]]") }
        return parts.isEmpty ? "" : parts.joined(separator: "\n\n") + "\n"
    }

    private static func value(_ source: Substring.UnicodeScalarView) -> Value? {
        let text = String(source).trimmingCharacters(in: .whitespaces)
        var rest = text.unicodeScalars[...]
        switch rest.first {
        case "\"":
            rest.removeFirst()
            guard let result = quoted(&rest) else { return nil }
            return isEnd(rest) ? .string(result) : nil
        case "'":
            rest.removeFirst()
            guard let result = literal(&rest) else { return nil }
            return isEnd(rest) ? .string(result) : nil
        case "[":
            rest.removeFirst()
            guard let items = strings(&rest) else { return nil }
            return isEnd(rest) ? .strings(items) : nil
        case "{":
            rest.removeFirst()
            return table(rest)
        default:
            break
        }
        return bare(String(rest.prefix { $0 != "#" }).trimmingCharacters(in: .whitespaces))
    }

    private static func bare(_ text: String) -> Value? {
        switch text {
        case "true": return .boolean(true)
        case "false": return .boolean(false)
        default:
            if let integer = Int(text) { return .integer(integer) }
            guard text.contains("."), text.allSatisfy({ "0123456789.-".contains($0) }), let number = Double(text) else { return nil }
            return .number(number)
        }
    }

    private static func isEnd(_ rest: Substring.UnicodeScalarView) -> Bool {
        let tail = String(rest).trimmingCharacters(in: .whitespaces)
        return tail.isEmpty || tail.unicodeScalars.first == "#"
    }

    private static func strings(_ rest: inout Substring.UnicodeScalarView) -> [String]? {
        var result: [String] = []
        while let scalar = rest.popFirst() {
            switch scalar {
            case " ", "\t", ",":
                continue
            case "\"":
                guard let item = quoted(&rest) else { return nil }
                result.append(item)
            case "'":
                guard let item = literal(&rest) else { return nil }
                result.append(item)
            case "]":
                return result
            default:
                return nil
            }
        }
        return nil
    }

    private static func table(_ text: Substring.UnicodeScalarView) -> Value? {
        var result: [String: Value] = [:]
        var rest = text
        var key = ""
        while let scalar = rest.popFirst() {
            switch scalar {
            case " ", "\t", ",":
                continue
            case "=":
                let name = key.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty, result[name] == nil, let item = item(&rest) else { return nil }
                result[name] = item
                key = ""
            case "}":
                return key.isEmpty && isEnd(rest) ? .table(result) : nil
            default:
                key.unicodeScalars.append(scalar)
            }
        }
        return nil
    }

    private static func item(_ rest: inout Substring.UnicodeScalarView) -> Value? {
        rest = rest.drop { $0 == " " || $0 == "\t" }
        switch rest.popFirst() {
        case "\"": return quoted(&rest).map(Value.string)
        case "'": return literal(&rest).map(Value.string)
        case "[": return strings(&rest).map(Value.strings)
        case let first?:
            var word = String(first)
            while let next = rest.first, next != ",", next != "}", next != " ", next != "\t" {
                word.unicodeScalars.append(rest.removeFirst())
            }
            return bare(word)
        case nil: return nil
        }
    }

    private static func literal(_ rest: inout Substring.UnicodeScalarView) -> String? {
        guard let end = rest.firstIndex(of: "'") else { return nil }
        defer { rest = rest[rest.index(after: end)...] }
        return String(rest[..<end])
    }

    private static func quoted(_ rest: inout Substring.UnicodeScalarView) -> String? {
        var result = String.UnicodeScalarView()
        var escaped = false
        while let scalar = rest.popFirst() {
            if escaped {
                switch scalar {
                case "n": result.append("\n")
                case "t": result.append("\t")
                case "\"", "\\": result.append(scalar)
                default: return nil
                }
                escaped = false
            } else if scalar == "\\" {
                escaped = true
            } else if scalar == "\"" {
                return String(result)
            } else {
                result.append(scalar)
            }
        }
        return nil
    }
}
