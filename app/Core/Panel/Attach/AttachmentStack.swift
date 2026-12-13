import Foundation

public struct AttachmentStack: Equatable, Sendable {
    public static let limit = 6
    public static let pile = 3

    public let fit: Int
    public private(set) var chips: [AttachmentChip] = [] {
        didSet {
            let apps = Dictionary(chips.compactMap { chip in chip.app.map { ($0, 1) } }, uniquingKeysWith: +)
            for index in chips.indices { chips[index].showsKind = chips[index].app.map { (apps[$0] ?? 0) > 1 } ?? false }
        }
    }
    public private(set) var selected: String?
    public private(set) var layout = AttachmentLayout()
    var pause: Duration = .seconds(1)
    private(set) var spreads = false
    var isMoving = false
    private var front: FrontApp?
    private var lead: String?
    private var sourceOrder: [String] = []

    public init(fit: Int = SpotTokens.attachmentFit) {
        self.fit = fit
    }

    public var selectedChip: AttachmentChip? {
        chips.first { $0.source == selected }
    }

    public var isOn: Bool {
        selected != nil
    }

    mutating func open(over front: FrontApp?, sources: [(source: String, look: AttachmentChip.Look?, picks: Bool)], at now: Date) {
        self.front = front
        sourceOrder = sources.map(\.source)
        selected = nil
        lead = nil
        spreads = false
        isMoving = false
        let kept = chips.filter { chip in chip.until.map { $0 > now } == true && sourceOrder.contains(chip.spot) }
        chips = sources.filter { source in source.picks && !kept.contains { $0.spot == source.source } }.map { AttachmentChip(source: $0.source, app: front?.bundleID, appName: front?.name, look: look(of: front?.bundleID, value: nil, own: $0.look), state: .unread) }
        kept.reversed().forEach { insert($0) }
        settle()
        place()
    }

    var end: Date? {
        chips.compactMap(\.until).min()
    }

    mutating func end(at now: Date) {
        chips.removeAll { $0.until.map { $0 <= now } == true }
        settle()
    }

    mutating func fill(_ source: String, with value: Thing, look own: AttachmentChip.Look?, until: Date? = nil) {
        let held = chips.first { $0.source == source } ?? chips.first { $0.source == AttachmentChip.spot(of: source) && $0.value == nil }
        let app = value.app ?? held?.app
        let name = app == held?.app ? held?.appName : app == front?.bundleID ? front?.name : nil
        var chip = AttachmentChip(source: source, app: app, appName: name, look: look(of: app, value: value, own: own), state: .ready(value))
        chip.until = until
        if let index = chips.firstIndex(where: { $0.source == source }) {
            chips[index] = chip
        } else if let held, let index = chips.firstIndex(of: held) {
            chips[index] = chip
            if selected == held.source { selected = source }
            if lead == held.source { lead = source }
        } else {
            insert(chip)
        }
        settle()
    }

    mutating func fail(_ source: String, _ failure: Failure, look own: AttachmentChip.Look?) {
        guard !chips.contains(where: { $0.source == source }) else { return mark(source, .failed(failure)) }
        insert(AttachmentChip(source: source, app: front?.bundleID, appName: front?.name, look: look(of: front?.bundleID, value: nil, own: own), state: .failed(failure)))
        settle()
    }

    mutating func mark(_ source: String, _ state: AttachmentChip.State) {
        guard let index = chips.firstIndex(where: { $0.source == source }), chips[index].state != state else { return }
        chips[index].state = state
    }

    mutating func remove(_ source: String) {
        chips.removeAll { $0.source == source }
        settle()
    }

    @discardableResult
    mutating func turn(by step: Int) -> Bool {
        let order = chips.map(\.source)
        guard !order.isEmpty else { return false }
        if let selected, let index = order.firstIndex(of: selected) {
            self.selected = order[(index + step % order.count + order.count) % order.count]
        } else {
            let front = (step < 0 ? layout.places.last : layout.places.first)?.chip.source
            self.selected = front.flatMap { order.contains($0) ? $0 : nil } ?? order[0]
        }
        let start = lead
        reveal(forward: step > 0)
        return lead != start
    }

    mutating func select(_ source: String) {
        guard chips.contains(where: { $0.source == source }) else { return }
        selected = source
        reveal(forward: false)
    }

    mutating func leave() {
        lead = selected ?? lead
        selected = nil
        spreads = false
    }

    mutating func spread() {
        spreads = true
    }

    mutating func fold() {
        lead = selected ?? lead
        spreads = false
    }

    mutating func place() {
        layout = AttachmentLayout(chips: chips, selection: selected, lead: lead, spreads: spreads, fit: fit)
    }

    private func look(of app: String?, value: Thing?, own: AttachmentChip.Look?) -> AttachmentChip.Look {
        if let icon = value?.icon { return AttachmentChip.Look(icon) }
        if let own, !own.isSymbol { return own }
        if app != nil, app == front?.bundleID, let path = front?.path { return .file(FileIcon(path: path)) }
        return own ?? .symbol(value?.kind.symbol ?? AttachmentChip.loadingSymbol)
    }

    private mutating func insert(_ chip: AttachmentChip) {
        let place = sourceOrder.firstIndex(of: chip.spot) ?? sourceOrder.count
        let index = chips.firstIndex { $0.spot == chip.spot || (sourceOrder.firstIndex(of: $0.spot) ?? sourceOrder.count) > place } ?? chips.endIndex
        chips.insert(chip, at: index)
    }

    private mutating func reveal(forward: Bool) {
        guard let selected, let index = chips.firstIndex(where: { $0.source == selected }) else { return }
        let start = lead.flatMap { lead in chips.firstIndex { $0.source == lead } } ?? 0
        guard (index - start + chips.count) % chips.count >= fit else { return }
        lead = forward ? chips[(index - fit + 1 + chips.count) % chips.count].source : selected
    }

    private mutating func settle() {
        if chips.count > Self.limit { chips = Array(chips.prefix(Self.limit)) }
        if let selected, !chips.contains(where: { $0.source == selected }) { self.selected = chips.first?.source }
        if let lead, !chips.contains(where: { $0.source == lead }) { self.lead = nil }
    }
}
