import Foundation

enum PageCall: NounCall {
    case read(String, tab: Bool)

    static let byteLimit = 16 << 20
    static let rule = CallRule(use: .network, used: "reached the network")
    static let agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    static let noun = CommandNoun("page", group: .mac, verbs: [
        CommandVerb(
            "read", "<url> [--tab]",
            "Prints the title=, price=, currency=, picture= and kind= of a product page, where kind= holds the words the page uses for what it sells, and read=false when the page hid from Openspot. With --tab it reads the page from a tab of a browser that shows the link, and adds app=.",
            rule: rule
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            return Self.read(fit.rest[0], tab: fit.has("--tab"))
        }
    ])

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        guard case .read(_, true) = self else { return rule }
        return ReadSources.browserRule
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .read(let url, let tab) = self else { return nil }
        if tab {
            let config = context.places.config
            return ReadSources.text(in: context) { sources, asks in
                let html = try await sources.tab(showing: url, html: true, in: config.read().browsers, asks: asks)
                return html.isEmpty ? "" : PageRead(html: html, url: url).block.text
            }
        }
        let fetch = context.places.fetch
        return CommandAnswer.work {
            let headers = ["User-Agent": Self.agent, "Accept": "text/html,application/xhtml+xml", "Accept-Language": "en-US,en;q=0.9"]
            switch await fetch.answer(url, method: "GET", headers: headers, body: nil, in: fetch.session(), limit: Self.byteLimit) {
            case .answered(_, let address, _, let body): return PageRead(html: body, url: address.isEmpty ? url : address).block.text
            case .failed(_, let message): throw SpotError.fault(message)
            }
        }
    }
}
