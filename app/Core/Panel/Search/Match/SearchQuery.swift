import Foundation

public struct SearchQuery: Equatable, Sendable {
    public let text: String
    public let forms: [String]
    private let typed: Form
    private let converted: [Form]
    private let plain: String

    public init(text: String, layouts: [KeyLayout] = KeyLayout.enabled) {
        self.text = text.replacing(/\R/, with: " ").trimmingCharacters(in: .whitespaces)
        plain = FoldedItem.plain(self.text)
        let typed = Form(self.text)
        self.typed = typed
        let candidates = Self.retyped(self.text, layouts: layouts) + Self.latin(self.text)
        var seen = [typed.words]
        forms = candidates.filter { candidate in
            let words = Form(candidate).words
            guard !seen.contains(words) else { return false }
            seen.append(words)
            return true
        }
        converted = forms.map(Form.init)
    }

    private static func retyped(_ text: String, layouts: [KeyLayout]) -> [String] {
        layouts.flatMap { from in layouts.filter { $0 != from }.compactMap { from.text(text, in: $0) } }
    }

    private static func latin(_ text: String) -> [String] {
        guard !text.allSatisfy(\.isASCII) else { return [] }
        return [text.applyingTransform(.toLatin, reverse: false)?.applyingTransform(.stripDiacritics, reverse: false)].compactMap { $0 }
    }

    public func matching(_ items: [SpotItem], recent: [String] = []) -> [SpotItem] {
        let weights = PickWeights(recent)
        return ranking(SearchIndex(items.map(\.searchText)), among: Array(items.indices)) { weights.weight(of: items[$0].run) }.map { items[$0] }
    }

    func ranking(_ index: SearchIndex, among offsets: [Int], weight: (Int) -> Double) -> [Int] {
        ranked(index, among: offsets, weight: weight)
            .sorted()
            .map(\.offset)
    }

    func narrows(to next: SearchQuery) -> Bool {
        guard let last = typed.words.last, next.text.hasPrefix(text) else { return false }
        let added = next.text.dropFirst(text.count)
        let staysShort = last.count + added.prefix { !$0.isWhitespace }.count < 3
            && next.text.allSatisfy { $0.isLetter || $0.isNumber || $0.isWhitespace }
        guard last.count >= 3 || added.first?.isWhitespace == true || staysShort else { return false }
        return next.forms.allSatisfy { form in forms.contains { form.hasPrefix($0) } }
    }

    public func matching(in lists: [ItemList], unpickedLimit: Int = .max, limit: Int = .max) -> [(list: Int, item: SpotItem)] {
        var search = PanelSearch()
        return search.matching(self, in: lists, unpickedLimit: unpickedLimit, limit: limit)
    }

    struct Ranked: Comparable {
        let rank: Int
        let weight: Double
        let offset: Int

        static func < (one: Ranked, two: Ranked) -> Bool {
            (one.rank, -one.weight, one.offset) < (two.rank, -two.weight, two.offset)
        }
    }

    func ranked(_ index: SearchIndex, among offsets: [Int], weight: (Int) -> Double) -> [Ranked] {
        index.withItems { folded in
            offsets.compactMap { offset in
                match(folded[offset]).map { Ranked(rank: $0, weight: weight(offset), offset: offset) }
            }
        }
    }

    static func best<Match: Comparable>(_ matches: [Match], count: Int) -> [Match] {
        guard count < matches.count else { return matches }
        var kept: [Match] = []
        kept.reserveCapacity(count + 1)
        for match in matches where kept.count < count || match < kept[kept.count - 1] {
            kept.insert(match, at: kept.firstIndex { match < $0 } ?? kept.count)
            if kept.count > count { kept.removeLast() }
        }
        return kept
    }

    static func tier(of rank: Int) -> Int {
        rank / 2 <= titleStartRank ? 0 : rank / 2 < keywordRank ? 1 : 2
    }

    func names(_ word: String) -> Bool {
        let letters = word.map(FoldedText.code)
        return !letters.isEmpty && ([typed] + converted).contains { $0.letters == letters }
    }

    func rank(ofAlias word: String) -> Int? {
        guard !typed.letters.isEmpty else { return nil }
        let letters = word.map(FoldedText.code)
        if letters.starts(with: typed.letters) { return Self.keywordRank * 2 }
        return converted.contains { letters.starts(with: $0.letters) } ? Self.keywordRank * 2 + 1 : nil
    }

    private static let titleStartRank = 1

    private static let keywordRank = 5

    private func match(_ item: FoldedItem) -> Int? {
        guard !typed.words.isEmpty else { return 0 }
        if let glyph = item.glyph, glyph == plain { return 0 }
        var best = Self.match(typed, in: item, loose: true).map { $0 * 2 }
        for form in converted {
            if let rank = Self.match(form, in: item, loose: false).map({ $0 * 2 + 1 }), rank < best ?? .max { best = rank }
        }
        return best
    }

    private static func match(_ form: Form, in item: FoldedItem, loose: Bool) -> Int? {
        guard form.letterBits & ~item.letterBits == 0 else { return nil }
        let title = item.title
        if title.letters.elementsEqual(form.letters) { return 0 }
        if title.letters.starts(with: form.letters) { return 1 }
        var rank = 0
        for word in form.words {
            guard let found = match(word, title: title, keywords: item.keywords, subtitle: item.subtitle, loose: loose) else { return nil }
            rank = max(rank, found)
        }
        return rank
    }

    private static func match(_ word: [UInt32], title: FoldedText, keywords: SearchIndex.Texts, subtitle: FoldedText?, loose: Bool) -> Int? {
        let inTitle = title.place(of: word)
        if inTitle == .wordStart { return 2 }
        if title.spellsAtWordStarts(word) || title.spellsAcrossGaps(word) { return 3 }
        if inTitle == .inside { return 4 }
        if keywords.contains(where: { $0.letters.starts(with: word) }) { return keywordRank }
        switch subtitle?.place(of: word) {
        case .wordStart: return 6
        case .inside: return 7
        case nil: break
        }
        if loose, word.count >= 3, title.spellsInOneWord(word) { return 8 }
        return nil
    }

    private struct Form: Equatable, Sendable {
        let letters: [UInt32]
        let words: [[UInt32]]
        let letterBits: UInt64

        init(_ text: String) {
            letters = text.map(FoldedText.code)
            words = text.split(whereSeparator: \.isWhitespace).map { $0.map(FoldedText.code) }
            letterBits = words.joined().reduce(0) { $0 | FoldedText.bit(of: $1) }
        }
    }
}
