import Foundation
@testable import OpenspotCore

struct SchemaRead {
    private let root: [String: Any]

    init(_ text: String) throws {
        root = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] ?? [:]
    }

    func faults(in toml: String) throws -> [String] {
        faults(.table(try Self.tree(of: ConfigDocument(text: toml))), root, at: "")
    }

    private static func tree(of document: ConfigDocument) -> [String: ConfigDocument.Value] {
        var tree: [String: ConfigDocument.Value] = [:]
        for key in document.keys { put(document.values[key], at: Manifest.path(key), in: &tree) }
        for section in document.sections {
            put(.table([:]), at: Manifest.path(section.name), in: &tree)
            for key in section.keys { put(section[key], at: Manifest.path(section.name) + Manifest.path(key), in: &tree) }
        }
        return tree
    }

    private static func put(_ value: ConfigDocument.Value?, at path: [String], in table: inout [String: ConfigDocument.Value]) {
        guard let name = path.first, let value else { return }
        guard path.count > 1 || value == .table([:]) else { return table[name] = value }
        var inner: [String: ConfigDocument.Value] = [:]
        if case .table(let held)? = table[name] { inner = held }
        put(value, at: Array(path.dropFirst()), in: &inner)
        table[name] = .table(inner)
    }

    private func faults(_ value: ConfigDocument.Value, _ schema: [String: Any], at place: String) -> [String] {
        if let name = (schema["$ref"] as? String)?.split(separator: "/").last {
            return faults(value, (root["$defs"] as? [String: [String: Any]])?[String(name)] ?? ["enum": []], at: place)
        }
        if let choices = schema["anyOf"] as? [[String: Any]] {
            return choices.contains { faults(value, $0, at: place).isEmpty } ? [] : ["\(place) fits no choice"]
        }
        if let names = schema["enum"] as? [String] {
            guard case .string(let text) = value, names.contains(text) else { return ["\(place) is not one of \(names)"] }
        }
        let types = schema["type"] as? [String] ?? (schema["type"] as? String).map { [$0] } ?? []
        guard types.isEmpty || !types.filter(Self.types(of: value).contains).isEmpty else { return ["\(place) is not \(types)"] }
        return switch value {
        case .string(let text): (schema["pattern"] as? String).map { text.range(of: $0, options: .regularExpression) == nil } == true ? ["\(place) does not match"] : []
        case .integer(let number): (schema["minimum"] as? Int).map { number < $0 } == true ? ["\(place) is too small"] : []
        case .number, .boolean: []
        case .strings(let texts): faults(texts, schema, at: place)
        case .table(let table): faults(table, schema, at: place)
        }
    }

    private func faults(_ texts: [String], _ schema: [String: Any], at place: String) -> [String] {
        let few = texts.count < schema["minItems"] as? Int ?? 0 ? ["\(place) has too few items"] : []
        return few + texts.flatMap { faults(.string($0), schema["items"] as? [String: Any] ?? [:], at: "\(place)[]") }
    }

    private func faults(_ table: [String: ConfigDocument.Value], _ schema: [String: Any], at place: String) -> [String] {
        let properties = schema["properties"] as? [String: [String: Any]] ?? [:]
        let patterns = schema["patternProperties"] as? [String: [String: Any]] ?? [:]
        let missing = (schema["required"] as? [String] ?? []).filter { table[$0] == nil }.map { "\(place) lacks \($0)" }
        return missing + table.sorted { $0.key < $1.key }.flatMap { key, value in
            let inner = "\(place).\(key)"
            if let known = properties[key] { return faults(value, known, at: inner) }
            if let pattern = patterns.first(where: { key.range(of: $0.key, options: .regularExpression) != nil }) { return faults(value, pattern.value, at: inner) }
            if schema["additionalProperties"] as? Bool == false { return ["\(inner) is unknown"] }
            return faults(value, schema["additionalProperties"] as? [String: Any] ?? [:], at: inner)
        }
    }

    private static func types(of value: ConfigDocument.Value) -> [String] {
        switch value {
        case .string: ["string"]
        case .integer: ["integer", "number"]
        case .number: ["number"]
        case .boolean: ["boolean"]
        case .strings: ["array"]
        case .table: ["object"]
        }
    }
}
