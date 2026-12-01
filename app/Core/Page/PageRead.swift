import Foundation

struct PageRead: Equatable, Sendable {
    let title: String
    let price: String
    let currency: String
    let picture: String
    let kind: String
    let isRead: Bool

    var block: TextBlock {
        let fields: [(String, String)] = [("title", title), ("price", price), ("currency", currency), ("picture", picture), ("kind", kind), ("read", isRead ? "true" : "false")]
        return TextBlock(fields: fields.filter { !$0.1.isEmpty }.map { TextBlock.Field(key: $0.0, value: $0.1) })
    }

    init(html: String, url: String) {
        let meta = Self.meta(in: html)
        let ld = Self.all(#"<script[^>]*application/ld\+json[^>]*>(.*?)</script>"#, in: html, options: [.caseInsensitive, .dotMatchesLineSeparators]).joined(separator: "\n")
        let fromLD = { (key: String, form: String) in Self.first(#""\#(key)"\s*:\s*\#(form)"#, in: ld, options: [.caseInsensitive, .dotMatchesLineSeparators]) }

        var title = Self.plain(meta["og:title"] ?? meta["twitter:title"] ?? Self.first(#"<title[^>]*>(.*?)</title>"#, in: html, options: [.caseInsensitive, .dotMatchesLineSeparators]) ?? "")
        title = title.replacing(#/(?i)^Amazon\.[a-z.]+\s*:\s*/#, with: "")
        if let short = Self.first(#"^(.{8,}?)\s+[|–—]\s+\S.*$"#, in: title) { title = short }
        if let short = Self.first(#"^(.{8,}?)\s+[-|–—]\s+(?:купити|купить|buy|shop|kaufen|kup|acheter|comprar|ціна|цена|price|замовити|заказать)\b.*$"#, in: title, options: .caseInsensitive) { title = short }
        let blocked = Self.has(#"^(just a moment|access denied|robot check|attention required|are you a human|pardon our interruption|403 forbidden|page not found|error)\b"#, in: title, options: .caseInsensitive)
        if blocked || !title.contains(where: \.isWhitespace) && Self.has(#"^[\w-]+\.[a-z.]+$"#, in: title, options: .caseInsensitive) { title = "" }
        isRead = !title.isEmpty
        if title.isEmpty { title = Self.slug(of: url) }
        if title.count > 118 { title = String(title.prefix(117)) + "…" }
        self.title = title

        let core = Self.first(#"id="(?:corePrice[^"]*|apex_desktop[^"]*|price_inside_buybox|priceblock_ourprice)"(.{0,4000})"#, in: html, options: .dotMatchesLineSeparators) ?? ""
        let amazon = Self.groups(#"a-price-symbol">([^<]*)<.*?a-price-whole">([\d.,]+)<.*?a-price-fraction">(\d+)"#, in: core, options: .dotMatchesLineSeparators).map { Self.plain("\($0[0])\($0[1]).\($0[2])") }
        var shown = Self.has(#"^https?://[^/]*amazon\."#, in: url) ? nil : Self.first(#"class=["'][^"']*price[^"']*["'][^>]*>\s*([^<]{0,12}\d[^<]{0,12})<"#, in: html, options: .caseInsensitive).map(Self.plain)
        if let found = shown, Self.currency(of: found).isEmpty { shown = nil }
        let tagged = Self.first(#"itemprop=["']price["'][^>]*content=["']([^"']+)"#, in: html, options: .caseInsensitive)
        let prices = [meta["product:price:amount"], meta["og:price:amount"], meta["price"], tagged, fromLD("price", #""?([\d.,]+)"#), fromLD("lowPrice", #""?([\d.,]+)"#), amazon, shown]
        price = prices.lazy.map { Self.number(in: $0) }.first { !$0.isEmpty } ?? ""
        let currencies = [meta["product:price:currency"], meta["og:price:currency"], meta["pricecurrency"], fromLD("priceCurrency", #""([A-Za-z]{3})""#), amazon, shown]
        currency = price.isEmpty ? "" : currencies.lazy.map { Self.currency(of: $0) }.first { !$0.isEmpty } ?? ""

        let image = meta["og:image:secure_url"] ?? meta["og:image"] ?? meta["twitter:image"] ?? meta["twitter:image:src"]
            ?? fromLD("image", #"\[?\s*"([^"]+)""#) ?? fromLD("image", #"\{[^}]*?"url"\s*:\s*"([^"]+)""#)
            ?? Self.first(#"data-old-hires="(https:[^"]+)""#, in: html) ?? Self.first(#""hiRes":"(https:[^"]+)""#, in: html)
            ?? Self.shownImage(in: html) ?? ""
        picture = Self.absolute(Self.plain(image), on: url)

        kind = Self.kind(html: html, ld: ld, meta: meta, category: Self.plain(fromLD("category", #""([^"]*)""#)))
    }

    private static let symbols: [(String, String)] = [
        (#"\$"#, "USD"), ("€", "EUR"), ("£", "GBP"), ("₴|грн", "UAH"), ("¥", "JPY"), ("zł", "PLN"), ("₹", "INR"), ("₩", "KRW")
    ]
    private static let codes = "USD|EUR|GBP|UAH|PLN|CHF|CZK|SEK|NOK|DKK|HUF|RON|BGN|TRY|ILS|AED|JPY|CNY|INR|KRW|CAD|AUD|NZD|BRL|MXN|SGD|HKD"

    static func number(in text: String?) -> String {
        guard let text else { return "" }
        let squeezed = text.filter { !$0.isWhitespace && $0 != "\u{a0}" && $0 != "\u{202f}" && $0 != "\u{2009}" }
        guard var number = first(#"(\d[\d.,]*)"#, in: squeezed) else { return "" }
        while number.last == "." || number.last == "," { number.removeLast() }
        if number.contains(","), number.contains(".") {
            if number.lastIndex(of: ",")! > number.lastIndex(of: ".")! {
                number = number.replacingOccurrences(of: ".", with: "")
                if let comma = number.firstIndex(of: ",") { number.replaceSubrange(comma...comma, with: ".") }
            } else {
                number = number.replacingOccurrences(of: ",", with: "")
            }
        } else if has(#"^\d+,\d{1,2}$"#, in: number) {
            number = number.replacingOccurrences(of: ",", with: ".")
        } else if number.contains(",") {
            number = number.replacingOccurrences(of: ",", with: "")
        } else if has(#"^\d{1,3}(\.\d{3})+$"#, in: number) {
            number = number.replacingOccurrences(of: ".", with: "")
        }
        guard has(#"^\d+(\.\d+)?$"#, in: number), let value = Double(number), value > 0 else { return "" }
        let fixed = String(format: "%.2f", value)
        return fixed.hasSuffix(".00") ? String(fixed.dropLast(3)) : fixed
    }

    static func currency(of text: String?) -> String {
        guard let text else { return "" }
        let upper = text.uppercased()
        if let symbol = symbols.first(where: { has($0.0, in: upper, options: .caseInsensitive) }) { return symbol.1 }
        return first(#"(?<![A-Za-z])(\#(codes))(?![A-Za-z])"#, in: upper) ?? ""
    }

    private static func meta(in html: String) -> [String: String] {
        var found: [String: String] = [:]
        for tag in all(#"<meta\b([^>]*)>"#, in: html, options: [.caseInsensitive, .dotMatchesLineSeparators]) {
            var attributes: [String: String] = [:]
            for pair in allGroups(#"([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))"#, in: tag) {
                attributes[pair[0].lowercased()] = pair.dropFirst().first { !$0.isEmpty } ?? ""
            }
            let key = (attributes["property"] ?? attributes["name"] ?? attributes["itemprop"] ?? "").lowercased()
            guard !key.isEmpty, let content = attributes["content"], !content.isEmpty, found[key] == nil else { continue }
            found[key] = content
        }
        return found
    }

    private static func shownImage(in html: String) -> String? {
        var firstLarge: String?
        for tag in all(#"<img\b([^>]*)>"#, in: html, options: [.caseInsensitive, .dotMatchesLineSeparators]) {
            var source = first(#"\b(?:data-src|data-original|data-lazy-src|src)\s*=\s*["']([^"']+)["']"#, in: tag, options: .caseInsensitive)
            if source == nil || source!.lowercased().hasPrefix("data:") { source = first(#"\bsrcset\s*=\s*["']\s*([^\s"',]+)"#, in: tag, options: .caseInsensitive) }
            guard let source, !source.lowercased().hasPrefix("data:") else { continue }
            if has(#"logo|icon|sprite|pixel|spacer|avatar|badge|flag|payment|banner|\.svg(?:$|\?)"#, in: source, options: .caseInsensitive)
                || has(#"\b(?:class|id|alt)\s*=\s*["'][^"']*(?:logo|icon|avatar|banner)"#, in: tag, options: .caseInsensitive) { continue }
            let width = first(#"\bwidth\s*=\s*["']?(\d+)"#, in: tag, options: .caseInsensitive).flatMap { Int($0) }
            if let width, width < 120 { continue }
            if has(#"itemprop\s*=\s*["']image|(?:class|id)\s*=\s*["'][^"']*(?:product|gallery|cover|zoom|main-?image|primary)"#, in: tag, options: .caseInsensitive) { return source }
            if firstLarge == nil, has(#"\.(?:jpe?g|png|webp|avif)(?:$|\?)"#, in: source, options: .caseInsensitive) || (width ?? 0) >= 200 { firstLarge = source }
        }
        return firstLarge
    }

    private static func absolute(_ image: String, on url: String) -> String {
        var image = image
        let origin = first(#"^(https?://[^/?#]+)"#, in: url)
        if image.hasPrefix("//") { image = "https:" + image }
        if !image.isEmpty, !has(#"^(?:https?:)?/"#, in: image), origin != nil {
            var path = (first(#"^https?://[^/?#]+(/[^?#]*/)"#, in: url) ?? "/") + image
            while let range = path.range(of: #"/(?!\.\./)[^/]+/\.\./"#, options: .regularExpression) { path.replaceSubrange(range, with: "/") }
            path = path.replacingOccurrences(of: "/./", with: "/")
            path = path.replacing(#/^/(?:\.\./)+/#, with: "/")
            image = path
        }
        if image.hasPrefix("/") { image = (origin ?? "") + image }
        if image.hasPrefix("http://") { image = "https://" + image.dropFirst("http://".count) }
        return has(#"^https://\S+$"#, in: image) ? image : ""
    }

    private static func slug(of url: String) -> String {
        let path = first(#"^https?://[^/?#]+([^?#]*)"#, in: url) ?? ""
        var best = ""
        for part in path.split(separator: "/") {
            var piece = String(part).replacing(#/(?i)\.(html?|php|aspx?)$/#, with: "")
            piece = piece.removingPercentEncoding ?? piece
            guard piece.contains(where: { $0 == "-" || $0 == "_" }), has(#"\p{L}{3}"#, in: piece) else { continue }
            if piece.count > best.count { best = piece }
        }
        best = best.replacing(#/[-_]+/#, with: " ")
        if has(#"\p{L}{3}.*\s"#, in: best) { best = best.replacing(#/(?i)(?:\s+[a-z]*\d\w*)+$/#, with: "") }
        best = best.trimmingCharacters(in: .whitespaces)
        return best.prefix(1).uppercased() + best.dropFirst()
    }

    private static func kind(html: String, ld: String, meta: [String: String], category: String) -> String {
        var crumbs = first(#"("BreadcrumbList".*?\])"#, in: ld, options: .dotMatchesLineSeparators).map { all(#""name"\s*:\s*"([^"]*)""#, in: $0).joined(separator: " ") } ?? ""
        for trail in all(#"<(?:nav|ol|ul|div)\b[^>]*(?:class|itemtype|id|aria-label)\s*=\s*["'][^"']*breadcrumb[^"']*["'][^>]*>(.{0,3000}?)</(?:nav|ol|ul)>"#, in: html, options: [.caseInsensitive, .dotMatchesLineSeparators]) {
            crumbs += " " + plain(trail.replacing(#/<[^>]+>/#, with: " "))
        }
        let types = all(#""@type"\s*:\s*"(\w+)""#, in: ld).filter { !["BreadcrumbList", "ListItem", "Offer", "AggregateOffer", "Organization", "WebSite", "WebPage", "Brand", "ImageObject"].contains($0) }
        let text = html.replacing(#/(?is)<script\b.*?<\/script>/#, with: "").replacing(#/<[^>]+>/#, with: " ")
        let cues = Set(all(#"\b(isbn|кількість сторінок|количество страниц|number of pages|print length|видавництво|издательство|перекладач|переводчик|палітурка|переплет)\b"#, in: text, options: .caseInsensitive).map { $0.lowercased() })
        let book = cues.count >= 2 || has(#"\bisbn\b[^0-9]{0,20}97[89]"#, in: text, options: .caseInsensitive) ? ["Book"] : []
        let pieces = [meta["og:type"] ?? ""] + types + [category, plain(crumbs)] + book
        var seen: Set<String> = []
        let kind = pieces.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }.joined(separator: " ")
        return kind.count > 200 ? String(kind.prefix(200)) : kind
    }

    static func plain(_ text: String?) -> String {
        guard var text else { return "" }
        let named = ["amp": "&", "quot": "\"", "apos": "'", "lt": "<", "gt": ">", "nbsp": " ", "ndash": "–", "mdash": "—"]
        text = replaced(#"&#x([0-9a-fA-F]+);"#, in: text) { UInt32($0, radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) } }
        text = replaced(#"&#(\d+);"#, in: text) { UInt32($0).flatMap(Unicode.Scalar.init).map { String(Character($0)) } }
        text = replaced(#"&(\w+);"#, in: text) { named[$0.lowercased()] }
        text = replaced(#"\\u([0-9a-fA-F]{4})"#, in: text) { UInt32($0, radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) } }
        text = text.replacingOccurrences(of: "\\/", with: "/")
        text = text.replacing(#/[\x00-\x1f\x7f]+/#, with: " ").replacing(#/\s+/#, with: " ")
        return text.trimmingCharacters(in: .whitespaces)
    }

    private static func replaced(_ pattern: String, in text: String, with replace: (String) -> String?) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        var result = text
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let whole = Range(match.range, in: text), let group = Range(match.range(at: 1), in: text), let new = replace(String(text[group])) else { continue }
            result.replaceSubrange(whole, with: new)
        }
        return result
    }

    private static func regex(_ pattern: String, _ options: NSRegularExpression.Options) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern, options: options)
    }

    static func has(_ pattern: String, in text: String, options: NSRegularExpression.Options = []) -> Bool {
        regex(pattern, options)?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    static func first(_ pattern: String, in text: String, options: NSRegularExpression.Options = []) -> String? {
        groups(pattern, in: text, options: options)?.first
    }

    private static func groups(_ pattern: String, in text: String, options: NSRegularExpression.Options = []) -> [String]? {
        guard let match = regex(pattern, options)?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return captures(of: match, in: text)
    }

    private static func all(_ pattern: String, in text: String, options: NSRegularExpression.Options = []) -> [String] {
        allGroups(pattern, in: text, options: options).compactMap(\.first)
    }

    private static func allGroups(_ pattern: String, in text: String, options: NSRegularExpression.Options = []) -> [[String]] {
        regex(pattern, options)?.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { captures(of: $0, in: text) } ?? []
    }

    private static func captures(of match: NSTextCheckingResult, in text: String) -> [String] {
        (1..<max(match.numberOfRanges, 1)).map { index in Range(match.range(at: index), in: text).map { String(text[$0]) } ?? "" }
    }
}
