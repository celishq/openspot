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
        var properties: [String: Any] = Manifest.shapes.mapValues(schema(of:))
        properties[Manifest.Triggers.table] = reference("on")
        var settings = table(reference("setting"))
        settings["properties"] = [GlobalKey.Act.float.setting: object(["default"], from: ["default": ["type": "string"]], required: ["default"]), AppSetting.sound.rawValue: ["anyOf": [["type": "object", "maxProperties": 0], reference("setting")]]]
        properties[Manifest.Setting.table] = settings
        properties[Manifest.Action.table] = table(reference("action"))
        properties[Manifest.Binding.table] = table(reference("binding"))
        properties[Manifest.Event.table] = table(table(reference("value")))
        properties[Manifest.authorsKey] = table(["type": "string", "pattern": "^[0-9a-f]{64}$"])
        properties[scripts] = table(reference("script"))
        return ["type": "object", "additionalProperties": false, "properties": properties]
    }

    private static func schema(of shape: Manifest.Shape) -> [String: Any] {
        switch shape {
        case .text: return ["type": "string"]
        case .texts: return reference("texts")
        case .number: return ["type": "number", "minimum": 1]
        case .flag: return ["type": "boolean"]
        case .word(let words): return ["type": "string", "enum": words]
        case .version: return ["type": "string", "pattern": MacVersion.pattern]
        case .frame: return ["type": "string", "pattern": "^[1-9][0-9]{2,3}x[1-9][0-9]{2,3}$"]
        case .folders:
            let folder: [String: Any] = ["type": "string", "pattern": "^[/~]"]
            return ["anyOf": [folder, ["type": "array", "items": folder]]]
        case .sizes:
            let size: [String: Any] = ["enum": SpotSize.all.map(\.name)]
            return ["anyOf": [size, ["type": "array", "items": size, "minItems": 1]]]
        case .uses: return reference("uses")
        }
    }

    private static var definitions: [String: Any] {
        var script = spot
        var scriptProperties = script["properties"] as? [String: Any] ?? [:]
        scriptProperties[scripts] = nil
        script["properties"] = scriptProperties
        let value: [String: Any] = ["type": ["string", "number", "boolean"]]
        let fields: [String: [String: Any]] = [
            "required": ["type": "boolean"], "private": ["type": "boolean"], "writes": ["type": "boolean"], "default": value, "description": ["type": "string"],
            "options": ["type": "array", "items": ["type": "string"]], "pattern": ["type": "string"], "title": ["type": "string"], "detail": ["type": "string"], "icon": ["type": "string"], "pictures": ["type": "string"], "confirm": ["type": "string"], "wait": ["type": "string"], "code": ["type": "string"],
            "offers": reference("texts"), "shortcut": ["type": "string"], "close": ["type": "boolean"], "when": ["type": "string"],
            Manifest.Action.takesKey: ["anyOf": [["type": "string"], ["type": "array", "items": ["type": "string"], "minItems": 1]]], "value": ["type": "string"], Manifest.Action.timeoutKey: age
        ].merging(Manifest.Action.flags.map { ($0, ["type": "boolean"]) }) { field, _ in field }
        var action = object(Manifest.Action.keys.union(Manifest.Action.appKeys).union([Manifest.Action.takesKey, Manifest.Action.timeoutKey]).union(Manifest.Action.flags), from: fields)
        var actionProperties = action["properties"] as? [String: Any] ?? [:]
        actionProperties[Manifest.Action.inputs] = table(reference("parameter"))
        actionProperties[Manifest.Action.outputs] = table(reference("parameter"))
        actionProperties[Manifest.Action.usesKey] = uses { _ in why }
        action["properties"] = actionProperties
        return [
            "texts": ["anyOf": [["type": "string"], ["type": "array", "items": ["type": "string"]]]],
            "setting": typed(ValueType.ofSettings, Manifest.Parameter.settingKeys, from: fields),
            "parameter": typed(ValueType.ofInputs, Manifest.Parameter.inputKeys, from: fields),
            "value": typed(ValueType.ofInputs.filter { $0.kind != .pipe }, Manifest.Parameter.inputKeys, from: fields),
            "action": action,
            "binding": object([Manifest.Binding.spotKey], from: [Manifest.Binding.spotKey: ["type": "string"]], required: [Manifest.Binding.spotKey]),
            "on": triggers,
            "uses": uses(use),
            "script": script
        ]
    }

    private static var why: [String: Any] { ["type": "string"] }
    private static var age: [String: Any] { ["type": "string", "pattern": "^0*[1-9][0-9]*[smhd]$"] }

    private static func old(_ shape: [String: Any]) -> [String: Any] {
        shape.merging(["deprecated": true]) { _, new in new }
    }

    private static func uses(_ shape: (SpotUse) -> [String: Any]) -> [String: Any] {
        ["type": "object", "additionalProperties": false, "properties": Dictionary(uniqueKeysWithValues: SpotUse.allCases.map { ($0.rawValue, SpotUse.free.contains($0) ? old(shape($0)) : shape($0)) } + SpotUse.deprecatedWords.map { ($0.key, old(shape($0.value))) })]
    }

    private static func typed(_ types: [ValueType], _ keys: Set<String>, from fields: [String: [String: Any]]) -> [String: Any] {
        let names = types.filter { $0.kind != .choice }.map(\.name)
        let choices = types.filter { $0.kind == .choice }.map(\.name)
        let options: [String: Any] = ["type": "array", "items": ["type": "string"], "minItems": 1]
        let pictures = "pictures", plain = keys.subtracting([pictures])
        let pictured = object(keys, from: fields.merging(["type": ["enum": [ValueType(.choice).name]], "options": options]) { _, new in new }, required: ["options", pictures, "type"])
        return ["anyOf": [
            ["enum": names],
            object(plain, from: fields.merging(["type": ["enum": names]]) { _, new in new }, required: ["type"]),
            object(plain, from: fields.merging(["type": ["enum": choices], "options": options]) { _, new in new }, required: ["options", "type"])
        ] + (keys.contains(pictures) ? [pictured] : [])]
    }

    private static func use(_ use: SpotUse) -> [String: Any] {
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
        let fills = ["^" + NSRegularExpression.escapedPattern(for: Manifest.Triggers.cache + "."): age]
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
