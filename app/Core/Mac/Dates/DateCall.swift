import Foundation

enum DateCall: NounCall, Equatable {
    case read(String?, TimeChoices)

    static let noun = CommandNoun("date", verbs: [
        CommandVerb(
            "read", "[--morning <h:mm>] [--evening <h:mm>] [--later <hours>] [--weekend saturday|sunday] [words...]",
            rule: CallRule(flags: [.pure, .readsInput])
        ) { words in
            guard let fit = words.fit,
                  let choices = TimeChoices(morning: fit.value("--morning"), evening: fit.value("--evening"), later: fit.value("--later"), weekend: fit.value("--weekend"))
            else { return nil }
            return Self.read(fit.rest.isEmpty ? nil : fit.rest.joined(separator: " "), choices)
        }
    ])

    static func block(of words: String, now: Date? = nil, zone: TimeZone = .current, choices: TimeChoices = TimeChoices(), languages: [String] = Locale.preferredLanguages, locale: Locale = .current) -> String {
        TimeWords(words, languages: languages, locale: locale).moment(now: now, zone: zone, choices: choices)?.block(in: zone, choices: choices) ?? ""
    }

    static func blocks(of lines: String, now: Date? = nil, zone: TimeZone = .current, choices: TimeChoices = TimeChoices(), languages: [String] = Locale.preferredLanguages, locale: Locale = .current) -> String {
        lines.split(whereSeparator: \.isNewline).map { line in
            TextBlock(fields: [.init(key: "words", value: String(line))]).text + block(of: String(line), now: now, zone: zone, choices: choices, languages: languages, locale: locale)
        }.joined(separator: "\n")
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .read(let words, let choices) = self else { return nil }
        if let words { return CommandAnswer.work { Self.block(of: words, choices: choices) } }
        return CommandAnswer.work { [stdin = context.stdin] in Self.blocks(of: await stdin.text(), choices: choices) }
    }
}
