import Foundation

enum BrowserCall: NounCall {
    case tab(String, description: Bool)
    case tabs(String)
    case page(String, html: Bool)
    case close(String, url: String?)
    case open(String, app: String?)

    static let noun = CommandNoun("browser", verbs: [
        CommandVerb(
            "tab", "<app> [--description]",
            rule: ReadSources.browserRule
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.tab(fit.rest[0], description: fit.has("--description"))
        },
        CommandVerb(
            "tabs", "<app>",
            rule: ReadSources.browserRule
        ) { $0.one.map(Self.tabs) },
        CommandVerb(
            "page", "<url> [--html]",
            rule: ReadSources.browserRule
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.page(fit.rest[0], html: fit.has("--html"))
        },
        CommandVerb(
            "close", "<app> [--url <url>]",
            rule: ReadSources.closeRule
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.close(fit.rest[0], url: fit.value("--url"))
        },
        CommandVerb(
            "open", "<url> [--app <app>]",
            rule: ReadSources.browserAct("opened a page")
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.open(fit.rest[0], app: fit.value("--app"))
        },
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let config = context.places.config
        if case .open(let url, _) = self, let refusal = context.caller?.pageRefusal(url) { return { CommandAnswer(errors: refusal + "\n", code: 1) } }
        return switch self {
        case .tab(let app, let description): ReadSources.work(in: context) { try await $0.tab(of: app, description: description, in: config.read().browsers, asks: $1) }
        case .tabs(let app): ReadSources.work(in: context) { try await $0.tabs(of: app, in: config.read().browsers, asks: $1) }
        case .page(let url, let html): ReadSources.text(in: context) { try await $0.tab(showing: url, html: html, in: config.read().browsers, asks: $1) }
        case .close(let app, let url): ReadSources.work(in: context) { try await $0.close(of: app, url: url, in: config.read().browsers, asks: $1) }
        case .open(let url, let app): ReadSources.work(in: context) { sources, _ in try await sources.open(url, in: app, browsers: config.read().browsers) }
        }
    }
}
