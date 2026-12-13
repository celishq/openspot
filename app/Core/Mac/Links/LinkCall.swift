import Foundation

enum LinkCall: NounCall {
    case read(url: String, wait: TimeInterval)

    static let defaultWait: TimeInterval = 10

    static let noun = CommandNoun("link", group: .mac, verbs: [
        CommandVerb(
            "read", "<url> [--wait seconds]",
            "Prints `url=`, `title=`, and the paths of the site's `icon=` and the page's `image=`, from the cache or from the page. With `--wait 0` it answers only from the cache.",
            rule: CallRule(use: .network, used: "read a link")
        ) { words in
            guard let fit = words.fit, fit.rest.count == 1 else { return nil }
            guard let wait = fit.value("--wait").map(TimeInterval.init) ?? defaultWait, wait >= 0 else { return nil }
            return Self.read(url: fit.rest[0], wait: wait)
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .read(let text, let wait) = self else { return nil }
        let cache = LinkCache(folder: AppCache.folder(environment: context.places.environment, home: context.places.home).appendingPathComponent("links", isDirectory: true))
        return CommandAnswer.work { [mac = context.mac.links] in
            guard let url = URL(string: text), ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host() != nil else {
                throw SpotError.failed(2, "Openspot reads only an http or https link: \(text).")
            }
            if let kept = cache.answer(for: url) { return kept.text }
            guard wait > 0 else { return cache.hint(for: url).text }
            guard let mac else { throw SpotError.fault("This Mac cannot read links.") }
            return try cache.keep(try await mac.read(url, wait: wait, icon: !cache.hasIcon(of: url)), of: url).text
        }
    }
}
