import Foundation

public enum ManifestSchema {
    public static let repoPath = "schema/spot.schema.json"
    static let scripts = "scripts"

    public static var text: String {
        json(document)
    }

    static func json(_ value: Any) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])) ?? Data()
        return String(decoding: data, as: UTF8.self) + "\n"
    }

    private static var document: [String: Any] {
        var schema = spot
        schema["$schema"] = "https://json-schema.org/draft/2020-12/schema"
        schema["title"] = Manifest.fileName
        schema["$defs"] = definitions
        return schema
    }

    private static var spot: [String: Any] {
        var properties: [String: Any] = [:]
        for key in Manifest.keys { properties[key] = reference("texts") }
        properties["stay"] = ["type": "boolean"]
        properties["enabled"] = ["type": "boolean"]
        properties["float-at"] = ["type": "string", "enum": Manifest.floatPlaces]
        properties[Manifest.mainKey] = ["type": "string"]
        properties["build"] = ["type": "string"]
        properties["test"] = ["type": "string"]
        properties[Manifest.protocolKey] = ["type": "number", "minimum": 1]
        properties[Manifest.filesKey] = ["type": "array", "items": ["type": "string"]]
        let size: [String: Any] = ["enum": SpotSize.all.map(\.name)]
        properties[Manifest.sizeKey] = ["anyOf": [size, ["type": "array", "items": size, "minItems": 1]]]
        properties[Manifest.Triggers.table] = reference("on")
        properties[Manifest.Setting.table] = table(["anyOf": [reference("type"), reference("setting")]])
        properties[Manifest.Action.table] = table(reference("action"))
        properties[Manifest.Binding.table] = table(reference("binding"))
        properties[Manifest.Event.table] = table(table(reference("parameter")))
        properties[Manifest.usesKey] = reference("uses")
        properties[Manifest.authorsKey] = table(["type": "string", "pattern": "^[0-9a-f]{64}$"])
        properties[scripts] = table(reference("script"))
        return ["type": "object", "additionalProperties": false, "properties": properties]
    }

    private static var definitions: [String: Any] {
        var script = spot
        var scriptProperties = script["properties"] as? [String: Any] ?? [:]
        scriptProperties[scripts] = nil
        script["properties"] = scriptProperties
        let names = ValueType.Kind.allCases.flatMap { $0 == .pipe ? [ValueType($0).name] : $0 == .item ? [ValueType.items.name] : [ValueType($0).name, ValueType($0, isList: true).name] }
        let value: [String: Any] = ["type": ["string", "number", "boolean"]]
        let fields: [String: [String: Any]] = [
            "type": reference("type"), "required": ["type": "boolean"], "default": value, "description": ["type": "string"],
            "options": ["type": "array", "items": ["type": "string"]], "pattern": ["type": "string"], "title": ["type": "string"], "detail": ["type": "string"], "icon": ["type": "string"], "confirm": ["type": "string"],
            "offers": ["type": "array", "items": ["type": "string"]], "shortcut": ["type": "string"], "close": ["type": "boolean"], "when": ["type": "string"],
            Manifest.Action.takesKey: ["type": "array", "items": ["type": "string"]], "value": ["type": "string"], Manifest.Action.timeoutKey: ["type": "string"]
        ].merging(Manifest.Action.flags.map { ($0, ["type": "boolean"]) }) { field, _ in field }
        let settingKeys = Manifest.Parameter.settingKeys
        let parameter: [String: Any] = ["anyOf": [reference("type"), object(Manifest.Parameter.inputKeys, from: fields, required: ["type"])]]
        var action = object(Manifest.Action.keys.union(Manifest.Action.appKeys).union([Manifest.Action.takesKey, Manifest.Action.timeoutKey]).union(Manifest.Action.flags), from: fields)
        var actionProperties = action["properties"] as? [String: Any] ?? [:]
        actionProperties[Manifest.Action.inputs] = table(reference("parameter"))
        actionProperties[Manifest.Action.outputs] = table(reference("parameter"))
        actionProperties[Manifest.Action.usesKey] = reference("uses")
        action["properties"] = actionProperties
        return [
            "texts": ["anyOf": [["type": "string"], ["type": "array", "items": ["type": "string"]]]],
            "type": ["enum": names],
            "setting": object(settingKeys, from: fields),
            "parameter": parameter,
            "action": action,
            "binding": object([Manifest.Binding.spotKey], from: [Manifest.Binding.spotKey: ["type": "string"]], required: [Manifest.Binding.spotKey]),
            "on": triggers,
            "uses": ["type": "object", "additionalProperties": false, "properties": Dictionary(uniqueKeysWithValues: SpotUse.allCases.map { ($0.rawValue, use($0)) })],
            "script": script
        ]
    }

    private static func use(_ use: SpotUse) -> [String: Any] {
        let why: [String: Any] = ["type": "string"]
        guard Manifest.listedUses.contains(use) else { return why }
        let site = object([Manifest.whyKey, Manifest.authorizeKey], from: [Manifest.whyKey: why, Manifest.authorizeKey: ["type": "boolean"]])
        return ["anyOf": [why, table(use == .network ? ["anyOf": [why, site]] : why)]]
    }

    private static func trigger(_ event: SpotEvent) -> [String: Any] {
        let isOn: [String: Any] = ["type": "boolean"]
        if event.days != nil { return ["anyOf": [isOn, object(["days"], from: ["days": ["type": "integer", "minimum": 1]], required: ["days"])]] }
        return event.takesValue ? ["type": ["boolean", "string"]] : isOn
    }

    private static var triggers: [String: Any] {
        let words: [String: Any] = ["type": "array", "items": ["type": "string"]]
        let own: [String: Any] = [
            Manifest.Triggers.command: words, Manifest.Triggers.search: ["type": "boolean"], Manifest.Triggers.schedule: words,
            Manifest.Triggers.every: ["type": "integer", "minimum": 1], Manifest.Triggers.pick: ["type": "string"],
            Manifest.Triggers.skipWhileHidden: words
        ]
        let events = SpotEvent.all.map { ($0.name, trigger($0) as Any) }
        let fills = ["^" + NSRegularExpression.escapedPattern(for: Manifest.Triggers.cache + "."): ["type": "string"]]
        return ["type": "object", "properties": own.merging(events) { key, _ in key }, "patternProperties": fills, "additionalProperties": ["type": "boolean"]]
    }

    private static func object(_ keys: Set<String>, from fields: [String: [String: Any]], required: [String] = []) -> [String: Any] {
        var properties: [String: Any] = [:]
        for key in keys { properties[key] = fields[key] ?? reference("texts") }
        var object: [String: Any] = ["type": "object", "additionalProperties": false, "properties": properties]
        if !required.isEmpty { object["required"] = required }
        return object
    }

    private static func table(_ value: [String: Any]) -> [String: Any] {
        ["type": "object", "additionalProperties": value]
    }

    private static func reference(_ name: String) -> [String: Any] {
        ["$ref": "#/$defs/\(name)"]
    }
}
