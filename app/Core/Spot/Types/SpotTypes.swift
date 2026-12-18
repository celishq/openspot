import Foundation

struct SpotTypes: Sendable {
    static let scriptFile = "openspot.d.ts"
    static let swiftFile = "Openspot.swift"
    static let views = "import AppKit\nimport SwiftUI\n\n" + ViewLibrary.prelude
    private static let reserved: Set<String> = [
        "break", "case", "catch", "class", "const", "continue", "default", "delete", "do", "else", "enum", "export", "extends", "false", "finally",
        "for", "func", "function", "if", "import", "in", "instanceof", "is", "let", "new", "null", "return", "self", "super", "switch", "this",
        "throw", "true", "try", "typeof", "var", "void", "where", "while", "with", "yield", "Type", "Protocol", "as", "init", "inout", "operator",
        "protocol", "repeat", "static", "struct", "subscript", "throws", "defer", "deinit", "extension", "fileprivate", "guard", "internal",
        "private", "public", "rethrows", "nil", "any", "some", "async", "await"
    ]

    let spot: Spot
    let bound: [String: Spot]

    var shapes: [CallShape] {
        CallShape.all(of: spot, bound: bound)
    }

    var commands: [UseCommand] {
        let bindings = Set(spot.bindings.map(\.name))
        return UseCommand.all(for: spot.uses).filter { !bindings.contains($0.noun) }
    }

    var settings: [Manifest.Parameter] {
        spot.settings.map(\.parameter)
    }

    static func key(_ name: String) -> String {
        let key = CommandSlot.identifier([name])
        return reserved.contains(key) ? key + "Value" : key
    }

    static func isPresent(_ parameter: Manifest.Parameter) -> Bool {
        parameter.isRequired || parameter.defaultValue != nil
    }

    var declarations: String {
        var lines = ["export type Value = string | number | boolean | (string | number | boolean)[]", ""]
        lines.append("export interface Settings \(Self.object(settings, present: Self.isPresent))")
        lines.append("")
        lines.append("export interface Inputs {")
        for shape in shapes {
            lines.append("  \(Self.quoted(shape.name)): \(shape.isLoose ? "Record<string, string | string[]>" : Self.object(Self.given(shape.inputs), present: Self.isPresent))")
        }
        lines += ["}", "", "export interface Outputs {"]
        for shape in shapes where !Self.given(shape.outputs).isEmpty {
            lines.append("  \(Self.quoted(shape.name)): \(Self.object(Self.given(shape.outputs), present: \.isRequired))")
        }
        lines += ["}", "", "export interface Events {"]
        for event in spot.events {
            lines.append("  \(Self.quoted(event.name)): \(Self.object(event.values, present: Self.isPresent))")
        }
        lines += ["}", "", "export interface Env {", "  settings: Settings", "  locale: string", "  currency: string", "  emit<E extends keyof Events>(event: E, values: Events[E]): Promise<void>", "  open(spot: string): Promise<void>", "  words(id: string, words: string, detail: string, options?: { parent?: string, class?: string }): Record<string, string>[]", "  group(id: string, title: string, parent?: string): Record<string, string>[]", "  item(block: Record<string, unknown> & { item: string }, press?: string): Record<string, unknown>[]","  cache: { get(name: string): Promise<{ value: string, age: number } | null>, set(name: string, value: string): Promise<void> }", "  fetch(url: string, options?: { method?: string, headers?: Record<string, string>, body?: string }): Promise<{ ok: boolean, status: number, url: string, headers: { get(name: string): string | null }, text(): Promise<string>, json(): Promise<any> }>", "  remoteSpot: { send(address: string, word: string, inputs?: Record<string, string>, options?: { authorize?: boolean }): Promise<string> }"]
        for (noun, verbs) in Dictionary(grouping: commands, by: \.noun).sorted(by: { $0.key < $1.key }) {
            lines.append("  \(Self.quoted(noun)): {")
            for verb in verbs {
                lines.append("    \(verb.method.isEmpty ? "" : Self.quoted(verb.method))<B extends boolean = false>(\(Self.parameters(of: verb.slots))): Promise<B extends true ? Uint8Array : string>")
            }
            lines.append("  }")
        }
        for binding in spot.bindings {
            guard let other = bound[binding.name] else {
                lines.append("  \(Self.quoted(binding.name)): { [action: string]: (inputs?: Record<string, Value>) => Promise<Record<string, string | string[]> | null> }")
                continue
            }
            lines.append("  \(Self.quoted(binding.name)): {")
            for action in other.actions {
                let optional = action.inputs.contains { $0.isRequired && $0.defaultValue == nil } ? "" : "?"
                let inputs = Self.object(action.inputs) { $0.isRequired && $0.defaultValue == nil }
                lines.append("    \(Self.quoted(action.id))<B extends boolean = false>(inputs\(optional): \(inputs), options?: { bytes?: B }): Promise<(B extends true ? Uint8Array : \(Self.object(Self.given(action.outputs), present: \.isRequired))) | null>")
            }
            lines.append("  }")
        }
        lines += [
            "}", "",
            "export type Answer<K> = string | Record<string, unknown>[] | (K extends keyof Outputs ? Outputs[K] : never) | void", "",
            "export type Handlers = { [K in keyof Inputs]?: (input: Inputs[K], env: Env) => Answer<K> | Promise<Answer<K>> }", ""
        ]
        return lines.joined(separator: "\n")
    }

    private static func parameters(of slots: [CommandSlot]) -> String {
        var parameters: [String] = []
        var isOptional = false
        for slot in slots where slot.isPositional {
            isOptional = isOptional || !slot.isRequired
            let type = switch slot.kind {
            case .pairs: "Record<string, Value>"
            case .words: "(string | number)[]"
            default: "string | number"
            }
            parameters.append("\(key(slot.key))\(isOptional ? "?" : ""): \(type)")
        }
        let fields = slots.filter { !$0.isPositional }.map { "\(quoted($0.key))?: \($0.kind == .flag ? "boolean" : "string | number | (string | number)[]")" }
        parameters.append("options?: { \((fields + ["stdin?: string | Uint8Array", "bytes?: B"]).joined(separator: "; ")) }")
        return parameters.joined(separator: ", ")
    }

    private static func given(_ parameters: [Manifest.Parameter]) -> [Manifest.Parameter] {
        parameters.filter { $0.type.kind != .pipe }
    }

    private static func object(_ parameters: [Manifest.Parameter], present: (Manifest.Parameter) -> Bool) -> String {
        guard !parameters.isEmpty else { return "{}" }
        return "{ " + parameters.map { "\(quoted($0.name))\(present($0) ? "" : "?"): \($0.type.script(options: $0.options))" }.joined(separator: "; ") + " }"
    }

    static func quoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
