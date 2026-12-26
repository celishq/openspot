import Foundation

struct ReadSources: Sendable {
    static let limit = 100_000
    static let finder = (bundleID: "com.apple.finder", name: "Finder")
    private static let finderScript = """
        tell application id "com.apple.finder"
            set found to {}
            repeat with picked in (get selection)
                set end of found to POSIX path of (picked as alias)
            end repeat
            return found
        end tell
        """

    static let accessibility = "accessibility"

    let mac: any MacReads
    let apps: any MacApps
    var copy: (@Sendable () async -> String?)?

    func automated(browsers: [Browser]) -> [String] {
        let browser = mac.defaultBrowser()
        return browsers.map(\.bundleID).filter { $0 == browser } + [Self.finder.bundleID]
    }

    func counted(_ records: [TextBlock], browsers: [Browser]) -> [TextBlock] {
        let automated = Set(automated(browsers: browsers))
        return records.filter { $0.value("app").map(automated.contains) == true }
    }

    func access(of app: String? = nil, browsers: [Browser], asks: Bool = false) async -> [TextBlock] {
        let ids = browsers.map(\.bundleID) + [Self.finder.bundleID]
        var records: [TextBlock] = []
        for bundleID in ids where app == nil || app == bundleID {
            guard let place = apps.place(of: bundleID) else { continue }
            records.append(Self.record([("app", bundleID), ("path", place), ("access", await mac.access(to: bundleID, asks: asks).rawValue)]))
        }
        if app == nil || app == Self.accessibility {
            records.append(Self.record([("app", Self.accessibility), ("access", mac.accessibility(asks: asks).rawValue)]))
        }
        return records
    }

    func tab(of bundleID: String, description: Bool, in browsers: [Browser], asks: Bool) async throws -> [TextBlock] {
        let browser = try find(bundleID, in: browsers)
        guard try await allows(browser.bundleID, named: name(of: browser), asks: asks),
              let values = await mac.run(description ? browser.describedScript : browser.script), let url = values.first, !url.isEmpty
        else { return [] }
        let title = values.dropFirst().first.flatMap { $0.isEmpty ? nil : $0 }
        let head = values.count > 2 ? PageHead(html: String(values[2].prefix(PageHead.byteLimit))).named(by: URL(string: url)) : PageHead()
        let about = [("site", head.site), ("description", head.description)].compactMap { key, value in value.map { (key, $0) } }
        return [Self.record([("url", url)] + (title.map { [("title", $0)] } ?? []) + (description ? about : []) + [("app", browser.bundleID)])]
    }

    func close(of bundleID: String, url: String?, in browsers: [Browser], asks: Bool) async throws -> [TextBlock] {
        let browser = try find(bundleID, in: browsers)
        guard try await allows(browser.bundleID, named: name(of: browser), asks: asks) else { return [Self.record([("closed", "false")])] }
        let answer = await mac.run(browser.closing(url))
        return [Self.record([("closed", answer?.first == "true" ? "true" : "false")])]
    }

    func open(_ url: String, in bundleID: String?, browsers: [Browser]) async throws -> [TextBlock] {
        guard let bundleID else {
            guard let link = URL(string: url), await mac.open(link) else { throw SpotError.failed(1, "Openspot cannot open \(url). No app on this Mac opens it.") }
            return []
        }
        let browser = try find(bundleID, in: browsers)
        guard let link = URL(string: url) else { throw SpotError.failed(1, "Openspot cannot open \(url). It is not a link.") }
        do {
            try await mac.open(link, in: browser.bundleID)
        } catch {
            throw SpotError.failed(1, "Openspot cannot open \(url) in \(name(of: browser)). \((error as? SpotError)?.reason ?? error.localizedDescription)")
        }
        return []
    }

    func tabs(of bundleID: String, in browsers: [Browser], asks: Bool) async throws -> [TextBlock] {
        let browser = try find(bundleID, in: browsers)
        guard try await allows(browser.bundleID, named: name(of: browser), asks: asks),
              let values = await mac.run(browser.tabsScript)
        else { return [] }
        return stride(from: 0, to: values.count - values.count % 5, by: 5).compactMap { start in
            let tab = values[start..<start + 5].map { $0 }
            guard !tab[0].isEmpty else { return nil }
            return Self.record([("url", tab[0])] + (tab[1].isEmpty ? [] : [("title", tab[1])])
                + [("window", tab[2]), ("index", tab[3]), ("active", tab[4]), ("app", browser.bundleID)])
        }
    }

    func selection(of bundleID: String, asks: Bool) async throws -> [TextBlock] {
        guard bundleID != Self.finder.bundleID else { return try await finder(asks: asks) }
        guard mac.accessibility(asks: asks) == .allowed else { throw ReadRefusal(reader: "the selected text", access: .accessibility).error }
        let selected = Self.filled(await mac.selectedText(of: bundleID))
        guard let text = selected != nil ? selected : Self.filled(await copied(from: bundleID)) else { return [] }
        return [Self.record([("text", text), ("app", bundleID)])]
    }

    func front() async -> [TextBlock] {
        guard let front = await apps.front() else { return [] }
        return [Self.record([("app", front.id), ("name", front.name)] + (front.path.map { [("path", $0)] } ?? []))]
    }

    private static func filled(_ text: String?) -> String? {
        text.map(cut).flatMap { $0.allSatisfy(\.isWhitespace) ? nil : $0 }
    }

    private func copied(from bundleID: String) async -> String? {
        guard let copy, await apps.front()?.id == bundleID, await mac.canCopy(in: bundleID) else { return nil }
        return await copy()
    }

    private func finder(asks: Bool) async throws -> [TextBlock] {
        guard try await allows(Self.finder.bundleID, named: Self.finder.name, asks: asks), let files = await mac.run(Self.finderScript), !files.isEmpty else { return [] }
        return [Self.record(files.map { ("file", $0) } + [("app", Self.finder.bundleID)])]
    }

    private func find(_ bundleID: String, in browsers: [Browser]) throws -> Browser {
        guard let browser = browsers.first(where: { $0.bundleID == bundleID }) else {
            throw SpotError.failed(1, Browser.unknown(bundleID, names: browsers.map(name)))
        }
        return browser
    }

    private func name(of browser: Browser) -> String {
        browser.name ?? apps.name(of: browser.bundleID) ?? browser.bundleID
    }

    private func allows(_ bundleID: String, named name: String, asks: Bool) async throws -> Bool {
        switch await mac.access(to: bundleID, asks: asks) {
        case .allowed: true
        case .unknown, .unread: false
        case .denied, .unasked: throw ReadRefusal(reader: name, access: .automation).error
        }
    }

    private static func cut(_ text: String) -> String {
        guard text.utf8.count > limit else { return text }
        return String(text[..<text.utf8.index(text.utf8.startIndex, offsetBy: limit)])
    }

    private static func record(_ fields: [(String, String)]) -> TextBlock {
        TextBlock(fields: fields.map { TextBlock.Field(key: $0.0, value: $0.1) })
    }
}
