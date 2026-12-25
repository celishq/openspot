import Foundation

enum ChannelCall: NounCall {
    case add(String, keep: Int?)
    case list
    case remove(String)
    case answer(String, version: String?, text: String?, isQuiet: Bool)

    private static let onlyPerson = "cannot change your channels. Only you can, in Settings › Channels or with `openspot channel` in Terminal."

    private static let onlyPress = "makes a channel only when you press its button."

    static let noun = CommandNoun("channel", verbs: [
        CommandVerb("add", "<name> [--keep <age>]", rule: CallRule(inShow: .changes("adds a channel"), flags: [.needsApp, .openToPress], onlyPerson: onlyPress)) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            guard let text = fit.value("--keep") else { return Self.add(fit.rest[0], keep: nil) }
            return Manifest.Triggers.age(orSeconds: text).map { Self.add(fit.rest[0], keep: Int($0)) }
        },
        CommandVerb("list", "", rule: CallRule(flags: .needsApp)) { $0.none ? Self.list : nil },
        CommandVerb("remove", "<channel>", rule: CallRule(inShow: .changes("removes a channel"), flags: .needsApp, onlyPerson: onlyPerson)) { $0.one.map(Self.remove) },
        CommandVerb("answer", "<message> [--version <version>] [--text <words>] [--quiet]", rule: CallRule(inShow: .changes("answers a message"), flags: .needsApp)) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.answer(fit.rest[0], version: fit.value("--version"), text: fit.value("--text"), isQuiet: fit.has("--quiet"))
        }
    ])

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        guard case .answer(_, _, nil, _) = self else { return rule }
        var rule = rule
        rule.flags.insert(.readsInput)
        return rule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard let app = context.app else { return CommandAnswer.notRunning("channel") }
        let caller = context.caller
        switch self {
        case .add(let name, let keep):
            if let caller, !caller.takesChannels {
                return CommandAnswer.work { throw SpotError.failed(1, "\(caller.name) has no setting of the type `[channel]`, so it can't use a channel.") }
            }
            let server = context.places.chosen(in: context.places.config.read()).api
            return CommandAnswer.work { try await app.addChannel(named: name, server: server, keep: keep ?? Channel.usualKeep, for: caller) }
        case .list:
            return CommandAnswer.work {
                let own = caller.map { $0.channels(in: CallContext.chosenSettings(of: $0.id, in: context.places)) }
                return await app.channels().filter { own?.contains($0.id) ?? true }.map(\.block).joined(separator: "\n")
            }
        case .remove(let id):
            return CommandAnswer.work { try await app.removeChannel(id); return "" }
        case .answer(let id, let version, let text, let isQuiet):
            let own = caller.map { $0.channels(in: CallContext.chosenSettings(of: $0.id, in: context.places)) }
            return {
                let words = if let text { text } else { await context.stdin.text() }
                do {
                    try await app.answer(message: id, version: version, with: words, among: own, isQuiet: isQuiet)
                    return CommandAnswer()
                } catch SpotError.failed(let code, let reason, _) {
                    return CommandAnswer(errors: "\(reason)\n", code: code)
                } catch {
                    return CommandAnswer(failure: error)
                }
            }
        }
    }
}
