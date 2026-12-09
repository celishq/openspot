import Foundation

enum BrowserCommand: NounCommand {
    case tab(String)
    case tabs(String)
    case page(String, html: Bool)
    case close(String, url: String?)
    case open(String, app: String?)

    static let noun = CommandNoun("browser", group: .mac, verbs: [
        CommandVerb(
            "tab", "<app>",
            "Prints the url=, title= and app= of the front tab of the front window of the browser <app>. It prints nothing when that browser is not running.",
            rule: ReadSources.browserRule
        ) { $0.one.map(Self.tab) },
        CommandVerb(
            "tabs", "<app>",
            "Prints a record for each tab of each window of the browser <app>: url=, title=, window= (1 is the front window), index= (its place in the window), active=true or false, and app=.",
            rule: ReadSources.browserRule
        ) { $0.one.map(Self.tabs) },
        CommandVerb(
            "page", "<url> [--html]",
            "Prints the url=, title= and app= of the open tab that shows the page, in any browser, or with --html the HTML of its page. It prints nothing when no tab shows it.",
            rule: ReadSources.browserRule
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.page(fit.rest[0], html: fit.has("--html"))
        },
        CommandVerb(
            "close", "<app> [--url url]",
            "Closes the front tab of the front window of the browser <app>, with --url only while it shows that page, and prints closed=true or false.",
            rule: ReadSources.browserAct("closed a tab")
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.close(fit.rest[0], url: fit.value("--url"))
        },
        CommandVerb(
            "open", "<url> [--app app]",
            "Opens the page in the browser <app>, or in the default browser.",
            rule: ReadSources.browserAct("opened a page")
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.open(fit.rest[0], app: fit.value("--app"))
        },
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let config = context.places.config
        return switch self {
        case .tab(let app): ReadSources.work(in: context) { try await $0.tab(of: app, in: config.read().browsers, asks: $1) }
        case .tabs(let app): ReadSources.work(in: context) { try await $0.tabs(of: app, in: config.read().browsers, asks: $1) }
        case .page(let url, let html): ReadSources.text(in: context) { try await $0.tab(showing: url, html: html, in: config.read().browsers, asks: $1) }
        case .close(let app, let url): ReadSources.work(in: context) { try await $0.close(of: app, url: url, in: config.read().browsers, asks: $1) }
        case .open(let url, let app): ReadSources.work(in: context) { try await $0.open(url, in: app, browsers: config.read().browsers, asks: $1) }
        }
    }
}
