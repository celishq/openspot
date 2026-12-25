import Foundation

public enum ClipboardCall: NounCall {
    case copy(ClipboardGiven, isSecret: Bool = false)
    case paste(ClipboardGiven?)
    case read(within: TimeInterval?, blocks: Bool = false)

    static let noun = CommandNoun("clipboard", verbs: [
        CommandVerb("copy", "[file]... [--text <words>] [--secret]", rule: CallRule(use: .clipboard, used: "copied to the clipboard", inShow: .changes("changes the clipboard"))) { words in
            guard let fit = words.fit else { return nil }
            let isSecret = fit.has("--secret")
            if let text = fit.value("--text") { return fit.rest.isEmpty ? Self.copy(.text(text), isSecret: isSecret) : nil }
            guard Self.isFiles(fit.rest), !isSecret || fit.rest.isEmpty else { return nil }
            return Self.copy(fit.rest.isEmpty ? .input : .files(fit.rest), isSecret: isSecret)
        },
        CommandVerb("paste", "[file]... [--text <words>]", rule: CallRule(use: .paste, used: "pasted the clipboard", inShow: .changes("types in the front app"), needs: [.accessibility])) { words in
            guard let fit = words.fit else { return nil }
            if let text = fit.value("--text") { return fit.rest.isEmpty ? Self.paste(.text(text)) : nil }
            guard Self.isFiles(fit.rest) else { return nil }
            return Self.paste(fit.rest.isEmpty ? nil : fit.rest == ["-"] ? .input : .files(fit.rest))
        },
        CommandVerb(
            "read", "[--within <age>] [--blocks]",
            rule: CallRule(use: .clipboardRead, used: "read the clipboard")
        ) { words in
            let isBlocks = words.fit?.has("--blocks") == true
            return Self.within(in: words.fit).map { Self.read(within: $0, blocks: isBlocks) }
        }
    ])

    private static func isFiles(_ words: [String]) -> Bool {
        !words.contains { $0.hasPrefix("--") }
    }

    static let withinForm = CommandForm("[--within <age>]")

    static func within(in fit: CommandForm.Words?) -> TimeInterval?? {
        guard let fit, fit.rest.isEmpty else { return nil }
        guard let within = fit.value("--within") else { return .some(nil) }
        let age = Manifest.Triggers.age(orSeconds: within)
        return age.flatMap { $0 > 0 ? .some($0) : nil }
    }

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        switch self {
        case .copy(.input, _), .paste(.input):
            var rule = rule
            rule.flags.insert(.readsInput)
            return rule
        default:
            return rule
        }
    }
}
