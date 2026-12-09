import Foundation

enum DateCommand: NounCommand, Equatable {
    case read(String?, TimeChoices)

    static let noun = CommandNoun("date", group: .mac, verbs: [
        CommandVerb(
            "read", "[--morning h:mm] [--evening h:mm] [--later hours] [--weekend saturday|sunday] [words...]",
            "With no words, it reads each line of stdin and prints a block for each, words= and what it names, so one call reads many. Prints the date that the words name, such as tomorrow 3pm, 2h, 251226, next christmas, later, the weekend or a date in a language of the Mac, as item=yyyy-MM-dd, with HH:mm in the zone of the Mac when they name a time, time=true or false, and at= in ISO 8601, at the morning for a day with no time. --morning (8:00) and --evening (19:00) set those times, --later (3) the hours that later waits, and --weekend (saturday) the day the weekend starts. It prints nothing when the words are more than a date.",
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
        return CommandAnswer.work { [input = context.input] in Self.blocks(of: await input(), choices: choices) }
    }
}
