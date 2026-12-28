import Foundation

extension SpotsModel {
    func peekRow(inFloat id: String? = nil) -> KeyRow {
        KeyRow("p", command: true, words: peekWords(inFloat: id)) { [self] _ in
            togglePeek(inFloat: id) ? true : nil
        }
    }

    var peekPageRows: [KeyRow] {
        [("pageup", -1.0), ("pagedown", 1.0)].map { name, step in
            KeyRow(name) { [self] _ in
                guard peekPane.isPeeking, openParts?.selectedPart?.isEditable != true, let rect = peekPane.rect else { return nil }
                scrollPeek(by: step * (rect.height - SpotTokens.peekTextFrame))
                return true
            }
        }
    }

    public func scrollPeek(by distance: CGFloat) {
        peekPane.scroll(by: distance)
    }

    var peekEscapeRow: KeyRow {
        KeyRow("escape") { [self] _ in
            guard peekPane.isPeeking else { return nil }
            closePeek()
            return true
        }
    }

    public func peekWords(inFloat id: String? = nil) -> String? {
        guard peekedItem(inFloat: id) != nil else { return nil }
        return isPeeking(inFloat: id) ? "Close Peek" : "Peek"
    }

    var peekedItem: SpotItem? {
        peekedItem(inFloat: nil)
    }

    func peekedItem(inFloat id: String?) -> SpotItem? {
        let item = if let id {
            runsByID[id].flatMap { $0.targetItem ?? $0.panel?.peekedField }
        } else {
            openSheetID == nil ? nil : target?.item ?? openParts?.peekedField
        }
        guard let item, peek(of: item) != nil else { return nil }
        return item
    }

    private func isPeeking(inFloat id: String?) -> Bool {
        id.map { floatLooks[$0]?.showsPeek == true } ?? peekPane.isPeeking
    }

    @discardableResult
    public func togglePeek(inFloat id: String? = nil) -> Bool {
        asOnePress {
            guard isPeeking(inFloat: id) || peekedItem(inFloat: id) != nil else { return false }
            if let id {
                change(floatLookOf: id) { $0.showsPeek.toggle() }
            } else {
                peekPane.isPeeking.toggle()
                takePeek()
            }
            return true
        }
    }

    func peek(of item: SpotItem) -> Peek? {
        if let kept = keptPeeks.first(where: { $0.item == item }) { return kept.peek }
        let peek = Peek(item: item)
        keptPeeks = [(item, peek)] + keptPeeks.prefix(Self.peeksKept - 1)
        return peek
    }

    private static let peeksKept = 4

    public var peekPlays: Bool {
        guard isShown, peekPane.isGrown, !peekPane.isPaused, case .video = peekPane.peek?.look else { return false }
        return true
    }

    func closePeek() {
        guard peekPane.isPeeking else { return }
        peekPane.isPeeking = false
        takePeek()
    }

    func dropPeekNow() {
        peekPane.isPeeking = false
        dropPeek()
    }

    func takePeek() {
        peekTakes += 1
        let pane = peekPane
        if openSheetID == nil, pane.isPeeking { pane.isPeeking = false }
        if openSheetID != pane.openedFor, openSheet?.list.opensPeek == true, peekedItem != nil {
            pane.openedFor = openSheetID
            if !pane.isPeeking { pane.isPeeking = true }
        }
        if openSheetID == nil, pane.openedFor != nil { pane.openedFor = nil }
        let next = pane.isPeeking ? peekedItem.flatMap(peek(of:)) : nil
        placePeek(beside: next == nil ? nil : openSheet?.sheetRect)
        if let next, next != pane.peek {
            let isSame = next.run == pane.peek?.run
            let isMeasured = next.isLaidOut && pane.peek?.isLaidOut == true
            pane.peek = next
            if pane.isPaused { pane.isPaused = false }
            if !isMeasured { pane.content = host.peekHeight(of: next) ?? 0 }
            if !isSame, pane.scroll != 0 { pane.scroll = 0 }
            if isSame, !next.isLaidOut { scrollPeek(by: 0) }
        }
        readAhead(around: next == nil ? nil : peekedItem)
    }

    private func readAhead(around item: SpotItem?) {
        guard let item else {
            peekPane.read = []
            return
        }
        let rows = openSheet?.list.shown ?? []
        let at = rows.firstIndex { $0.run == item.run }
        let around = [item] + [at.map { $0 + 1 }, at.map { $0 - 1 }].compactMap { $0 }.filter(rows.indices.contains).map { rows[$0] }
        let looks = around.compactMap(peek(of:)).filter(\.isRead).map(\.look)
        guard looks != peekPane.read else { return }
        peekPane.read = looks
        host.readAhead(looks)
    }

    private func placePeek(beside sheet: CGRect?) {
        let pane = peekPane
        guard let sheet, isShown else {
            guard pane.rect != nil else { return }
            guard isShown else { return dropPeek() }
            guard pane.phase != .closed else { return }
            change(.grow(isOpen: false), {
                pane.phase = .closed
            }, completion: { [weak self] in
                guard !pane.isOpen else { return }
                self?.dropPeek()
            })
            return
        }
        let width = SpotTokens.peekWidth
        let right = host.hasRoomRight(of: sheet, for: width + SpotTokens.peekGap)
        let rect = CGRect(x: right ? sheet.maxX + SpotTokens.peekGap : sheet.minX - SpotTokens.peekGap - width, y: sheet.minY, width: width, height: min(SpotTokens.peekHeight, sheet.height))
        guard rect != pane.rect || pane.phase == .closed else { return }
        let isNew = pane.rect == nil
        if rect != pane.rect {
            host.reach(rect)
            let side = 2 * SpotTokens.cardRadius
            let source = CGRect(x: right ? sheet.maxX - side : sheet.minX, y: rect.minY, width: side, height: rect.height)
            if source != pane.source { pane.source = source }
            pane.rect = rect
        }
        if isNew {
            pane.phase = .growing
            host.nextFrame { [weak self] in
                guard let self, pane.phase == .growing else { return }
                guard pane.rect != nil, pane.isPeeking else { return pane.phase = .closed }
                grow()
            }
        } else if pane.phase == .closed {
            grow()
        }
    }

    private func grow() {
        let pane = peekPane
        change(.grow(isOpen: true), { pane.phase = .open }, completion: {
            guard pane.phase == .open else { return }
            pane.phase = .grown
        })
    }

    private func dropPeek() {
        let pane = peekPane
        pane.phase = .closed
        if pane.peek != nil { pane.peek = nil }
        if pane.rect != nil { pane.rect = nil }
        if pane.source != nil { pane.source = nil }
        host.reach(nil)
    }
}
