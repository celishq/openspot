import Foundation

enum LinkCall: NounCall {
    case read(urls: [String], wait: TimeInterval, cached: Bool)

    static let defaultWait: TimeInterval = 10

    static let noun = CommandNoun("link", verbs: [
        CommandVerb(
            "read", "[--cached] [--wait <seconds>] <url>...",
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
        return { [mac = context.mac.links, clock = RunClock()] in
            var blocks: [String] = []
            var failures: [String] = []
            for text in texts {
                guard let url = URL(string: text), ["http", "https"].contains(url.scheme?.lowercased() ?? ""), let host = url.host() else {
                    return CommandAnswer(errors: "Openspot reads only an http or https link: \(text).\n", code: 2)
                }
                if let caller = context.caller, let refusal = caller.siteRefusal(host) { return CommandAnswer(errors: refusal + "\n", code: 1) }
                var page = cache.page(of: url)
                if page == nil, !cached {
                    let deadline = clock.now().addingTimeInterval(wait)
                    do {
                        guard let mac else { throw SpotError.fault("This Mac cannot read links.") }
                        let read = try await mac.read(url, wait: wait, icon: cache.icon(of: url) == nil)
                        try cache.keep(read, of: url)
                        page = read
                    } catch {
                        failures.append((error as? SpotError)?.reason ?? error.localizedDescription)
                        try? await Self.keepIcon(of: url, in: cache, from: mac, wait: deadline.timeIntervalSince(clock.now()).rounded(.up))
                    }
                }
                blocks.append((page ?? LinkPage()).block(of: url, icon: cache.icon(of: url)).text)
            }
            return CommandAnswer(output: blocks.joined(separator: "\n"), errors: failures.map { $0 + "\n" }.joined(), code: failures.isEmpty ? 0 : 1)
        }
    }

    private static func keepIcon(of url: URL, in cache: LinkCache, from mac: (any MacLinks)?, wait: TimeInterval) async throws {
        guard let mac, wait > 0, let home = Site(of: url)?.home, home != url, cache.icon(of: url) == nil else { return }
        try cache.keep(try await mac.read(home, wait: wait, icon: true), of: home)
    }
}
