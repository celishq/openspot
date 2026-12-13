import Foundation

enum LinkCall: NounCall {
    case read(urls: [String], wait: TimeInterval, cached: Bool)

    static let defaultWait: TimeInterval = 10

    static let noun = CommandNoun("link", group: .mac, verbs: [
        CommandVerb(
            "read", "[--cached] [--wait seconds] <url>...",
            "Prints a block for each link: `url=`, `title=` and the path of its site's `icon=`. With `--cached` it answers only from what Openspot kept.",
            rule: CallRule(use: .network, used: "read a link")
        ) { words in
            guard let fit = words.fit, !fit.rest.isEmpty else { return nil }
            guard let wait = fit.value("--wait").map(TimeInterval.init) ?? defaultWait, wait > 0 else { return nil }
            return Self.read(urls: fit.rest, wait: wait, cached: fit.has("--cached"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .read(let texts, let wait, let cached) = self else { return nil }
        let cache = LinkCache.standard(context.places)
        return { [mac = context.mac.links] in
            var blocks: [String] = []
            var failures: [String] = []
            for text in texts {
                guard let url = URL(string: text), ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host() != nil else {
                    return CommandAnswer(errors: "Openspot reads only an http or https link: \(text).\n", code: 2)
                }
                if let kept = cache.answer(for: url) {
                    blocks.append(kept.text)
                } else if cached {
                    blocks.append(cache.hint(for: url).text)
                } else {
                    do {
                        guard let mac else { throw SpotError.fault("This Mac cannot read links.") }
                        blocks.append(try cache.keep(try await mac.read(url, wait: wait, icon: cache.icon(of: url).kept() == nil), of: url).text)
                    } catch {
                        blocks.append(cache.hint(for: url).text)
                        failures.append((error as? SpotError)?.reason ?? error.localizedDescription)
                    }
                }
            }
            return CommandAnswer(output: blocks.joined(separator: "\n"), errors: failures.map { $0 + "\n" }.joined(), code: failures.isEmpty ? 0 : 1)
        }
    }
}
