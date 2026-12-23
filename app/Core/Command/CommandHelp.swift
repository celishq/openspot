import Foundation

public struct CommandHelp: Sendable {
    struct Entry: Encodable {
        let command: String
        let form: String
        let about: String
        let group: String
        let effect: String
        let does: String?
        let needsApp: Bool
        let use: String?
    }

    static let hint = "Run `openspot help` to see each command.\n"

    let nouns: [CommandNoun]
    let guide: Guide?

    init(nouns: [CommandNoun], guide: Guide? = nil) {
        self.nouns = nouns
        self.guide = guide
    }

    private var gists: CommandGists {
        guide?.gists ?? .none
    }

    var text: String {
        let shown = nouns.filter { !$0.shown.isEmpty }
        let rows = gists.nouns.filter { row in shown.contains { $0.name == row.name } }
        let rest = shown.filter { noun in !rows.contains { $0.name == noun.name } }
        let groups = gists.pages.map { page in (page, rows.filter { $0.page == page }.map { ($0.name, $0.text) }) }
            + (rest.isEmpty ? [] : [("Commands", rest.map { ($0.name, "") })])
        let width = (shown.map(\.name.count).max() ?? 0) + 2
        let body = groups.map { page, lines in page + "\n" + lines.map { Self.row($0.0, $0.1, width: width) }.joined() }
        let foot = [("openspot help <noun>", "Prints the verbs of a noun."), ("openspot guide", "Prints the guide to building a spot."), ("openspot help --json", "Prints every verb as JSON.")]
        return "Usage: openspot <noun> <verb> [arguments]\n\n" + body.joined(separator: "\n") + "\n" + foot.map { Self.row($0.0, $0.1, width: 24, indent: "") }.joined()
    }

    func help(of noun: CommandNoun, verb words: [String] = []) -> String {
        let verbs = noun.shown.filter { Array($0.words.prefix(words.count)) == words }
        if let verb = verbs.first(where: { $0.words == words }), verbs.count == 1 || !words.isEmpty {
            return guide?.entry(of: command(noun, verb)).map { Self.stating(CommandFacts(verb), in: $0.text) } ?? usage(noun, verb)
        }
        return verbs.isEmpty ? "" : list(of: noun, verbs: verbs, words: words)
    }

    private static func stating(_ facts: CommandFacts, in entry: String) -> String {
        var parts = entry.trimmingCharacters(in: .newlines).components(separatedBy: "\n\n")
        parts.insert(facts.line, at: min(2, parts.count))
        return parts.joined(separator: "\n\n") + "\n"
    }

    private func list(of noun: CommandNoun, verbs: [CommandVerb], words: [String] = []) -> String {
        let isBare = verbs.contains { $0.words.isEmpty }
        let named = (verbs.filter(\.words.isEmpty) + verbs.filter { !$0.words.isEmpty }).map { verb in (name: isBare ? command(noun, verb) : verb.words.dropFirst(words.count).joined(separator: " "), gist: gists.verbs[command(noun, verb)]) }
        let pages = named.map { $0.gist?.page ?? "" }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let width = (named.map(\.name.count).max() ?? 0) + 2
        let body = pages.map { page in
            (pages.count > 1 && !page.isEmpty ? page + "\n" : "") + named.filter { ($0.gist?.page ?? "") == page }.map { Self.row($0.name, $0.gist?.text ?? "", width: width) }.joined()
        }
        let path = (["openspot", noun.name] + words).joined(separator: " ")
        let page = noun.guide.map { "Run `openspot guide \($0)` for its page.\n" } ?? ""
        return "Usage: \(path) \(isBare ? "[<verb>]" : "<verb>")\n\n" + body.joined(separator: "\n") + "\nRun `openspot help \((["\(noun.name)"] + words).joined(separator: " ")) <verb>` for one verb.\n" + page
    }

    private func command(_ noun: CommandNoun, _ verb: CommandVerb) -> String {
        ([noun.name] + verb.words).joined(separator: " ")
    }

    private func usage(_ noun: CommandNoun, _ verb: CommandVerb) -> String {
        "Usage: " + (["openspot", noun.name] + verb.words + (verb.form.isEmpty ? [] : [verb.form])).joined(separator: " ") + "\n"
    }

    private static func row(_ name: String, _ gist: String, width: Int, indent: String = "  ") -> String {
        gist.isEmpty ? indent + name + "\n" : indent + name.padding(toLength: width, withPad: " ", startingAt: 0) + gist + "\n"
    }

    var entries: [Entry] {
        nouns.flatMap { noun in
            noun.shown.map { verb in
                let (effect, does) = verb.rule.act
                let gist = gists.verbs[command(noun, verb)]
                return Entry(
                    command: (["openspot", noun.name] + verb.words).joined(separator: " "), form: verb.form,
                    about: gist?.text ?? "", group: gist?.page ?? "",
                    effect: effect, does: does, needsApp: verb.rule.flags.contains(.needsApp), use: verb.rule.use?.rawValue
                )
            }
        }
    }

    func unknown(_ parts: [String]) -> String {
        let first = "openspot cannot do this: \(parts.joined(separator: " "))\n"
        guard let word = parts.first else { return first + Self.hint }
        let rest = Array(parts.dropFirst())
        guard let noun = nouns.first(where: { $0.name == word }) else {
            guard let close = Self.closest(to: word, in: nouns.filter { !$0.shown.isEmpty }.map(\.name)),
                  let noun = nouns.first(where: { $0.name == close })
            else { return first + Self.hint }
            return first + "Did you mean `\(suggestion(noun, rest))`?\n\n" + brief(noun)
        }
        if let verb = noun.verb(of: rest), !verb.words.isEmpty || noun.shown.count == 1 {
            return first + "\n" + usage(noun, verb) + "Run `openspot help \(command(noun, verb))` for more.\n"
        }
        guard let verb = rest.first else { return first + "`openspot \(noun.name)` needs a verb.\n\n" + brief(noun) }
        let close = Self.closest(to: verb, in: noun.shown.compactMap(\.words.first)).map { _ in suggestion(noun, rest) }
        return first + (close.map { "Did you mean `\($0)`?\n" } ?? "") + "\n" + brief(noun)
    }

    private func brief(_ noun: CommandNoun) -> String {
        guard noun.shown.count > 1 else { return noun.shown.first.map { usage(noun, $0) } ?? "" }
        return list(of: noun, verbs: noun.shown)
    }

    private func suggestion(_ noun: CommandNoun, _ rest: [String]) -> String {
        let verbs = noun.shown.compactMap(\.words.first)
        let fixed = rest.first.flatMap { verbs.contains($0) ? $0 : Self.closest(to: $0, in: verbs) }
        let words = fixed.map { [$0] + rest.dropFirst() } ?? rest
        return (["openspot", noun.name] + words).joined(separator: " ")
    }

    static func closest(to word: String, in names: [String]) -> String? {
        guard !word.hasPrefix("-"), word.count >= 2 else { return nil }
        let close = names.filter { name in
            name.count >= 3 && word.count >= 3 && (word.hasPrefix(name) || name.hasPrefix(word))
                || distance(word, name) <= max(1, min(word.count, name.count) / 3)
        }
        return close.min { distance(word, $0) < distance(word, $1) }
    }

    private static func distance(_ one: String, _ other: String) -> Int {
        let one = Array(one), other = Array(other)
        var row = Array(0...other.count)
        for (index, letter) in one.enumerated() {
            var next = [index + 1]
            for (place, match) in other.enumerated() {
                next.append(min(row[place + 1] + 1, next[place] + 1, row[place] + (letter == match ? 0 : 1)))
            }
            row = next
        }
        return row[other.count]
    }
}
