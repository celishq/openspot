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
        chips.first { $0.id == selected }
    }

    public var isOn: Bool {
        selected != nil
    }

    mutating func open(over front: FrontApp?, sources: [(source: String, look: AttachmentChip.Look?, picks: Bool)]) {
        self.front = front
        sourceOrder = sources.map(\.source)
        selected = nil
        lead = nil
        spreads = false
        isMoving = false
        chips = sources.filter(\.picks).map { AttachmentChip(source: $0.source, app: front?.bundleID, appName: front?.name, look: look(of: front?.bundleID, value: nil, own: $0.look), state: .unread) }
        settle()
        place()
    }

    mutating func fill(_ source: String, with values: [Subject], look own: AttachmentChip.Look?) {
        let held = chips.first { $0.source == source }
        var payloads: [Subject.Payload] = []
        let fresh = values.filter { value in
            guard !payloads.contains(value.payload) else { return false }
            payloads.append(value.payload)
            return true
        }
        let made = fresh.enumerated().map { index, value in
            let app = value.app ?? (index == 0 ? held?.app : nil)
            let name = app == held?.app ? held?.appName : app == front?.bundleID ? front?.name : nil
            return AttachmentChip(source: source, index: index, app: app, appName: name, look: look(of: app, value: value, own: own), state: .ready(value))
        }
        if let at = chips.firstIndex(where: { $0.source == source }) {
            chips.removeAll { $0.source == source }
            chips.insert(contentsOf: made, at: min(at, chips.count))
        } else {
            made.forEach { insert($0) }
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
        let order = chips.map(\.id)
        guard !order.isEmpty else { return false }
        if let selected, let index = order.firstIndex(of: selected) {
            self.selected = order[(index + step % order.count + order.count) % order.count]
        } else {
            let front = (step < 0 ? layout.places.last : layout.places.first)?.chip.id
            self.selected = front.flatMap { order.contains($0) ? $0 : nil } ?? order[0]
        }
        let start = lead
        reveal(forward: step > 0)
        return lead != start
    }

    mutating func select(_ id: String) {
        guard chips.contains(where: { $0.id == id }) else { return }
        selected = id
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

    private func look(of app: String?, value: Subject?, own: AttachmentChip.Look?) -> AttachmentChip.Look {
        if let icon = value?.icon { return AttachmentChip.Look(icon) }
        if let own, !own.isSymbol { return own }
        if app != nil, app == front?.bundleID, let path = front?.path { return .file(FileIcon(path: path)) }
        return own ?? .symbol(value?.kind.symbol ?? AttachmentChip.loadingSymbol)
    }

    private mutating func insert(_ chip: AttachmentChip) {
        let place = sourceOrder.firstIndex(of: chip.source) ?? sourceOrder.count
        let index = chips.firstIndex { (sourceOrder.firstIndex(of: $0.source) ?? sourceOrder.count) > place } ?? chips.endIndex
        chips.insert(chip, at: index)
    }

    private mutating func reveal(forward: Bool) {
        guard let selected, let index = chips.firstIndex(where: { $0.id == selected }) else { return }
        let start = lead.flatMap { lead in chips.firstIndex { $0.id == lead } } ?? 0
        guard (index - start + chips.count) % chips.count >= fit else { return }
        lead = forward ? chips[(index - fit + 1 + chips.count) % chips.count].id : selected
    }

    private mutating func settle() {
        while chips.count > Self.limit, let more = chips.lastIndex(where: { $0.id != $0.source }) { chips.remove(at: more) }
        if chips.count > Self.limit { chips = Array(chips.prefix(Self.limit)) }
        if let selected, !chips.contains(where: { $0.id == selected }) { self.selected = chips.first?.id }
        if let lead, !chips.contains(where: { $0.id == lead }) { self.lead = nil }
    }
}
