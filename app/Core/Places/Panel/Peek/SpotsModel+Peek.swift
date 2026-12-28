import Foundation

extension SpotsModel {
    func peekRow(of id: String?, in place: SheetPlace = .panel) -> KeyRow {
        KeyRow("p", command: true, words: peekWords(of: id, in: place)) { [self] _ in
            togglePeek(of: id, in: place) ? true : nil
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

    public func peekWords(of id: String?, in place: SheetPlace = .panel) -> String? {
        guard let id, peekSource(of: id, in: place) != nil else { return nil }
        return isPeeking(id, in: place) ? "Close Peek" : "Peek"
    }

    private var openPeekSource: PeekSource? {
        openSheetID.flatMap { peekSource(of: $0, in: .panel) }
    }

    private func peekSource(of id: String, in place: SheetPlace) -> PeekSource? {
        guard let run = runsByID[id] else { return nil }
        let parts = place == .panel ? shownParts(of: id) : run.panel
        guard let source = run.targetItem.map(PeekSource.item) ?? parts?.peekedField, peek(of: source) != nil else { return nil }
        return source
    }

    func peek(of id: String, in place: SheetPlace) -> Peek? {
        peekSource(of: id, in: place).flatMap(peek(of:))
    }

    private func isPeeking(_ id: String, in place: SheetPlace) -> Bool {
        switch place {
        case .panel: peekPane.isPeeking
        case .float: floatLooks[id]?.showsPeek == true
        }
    }

    @discardableResult
    public func togglePeek(of id: String?, in place: SheetPlace = .panel) -> Bool {
        asOnePress {
            guard let id, isPeeking(id, in: place) || peekSource(of: id, in: place) != nil else { return false }
            switch place {
            case .panel:
                peekPane.isPeeking.toggle()
                takePeek()
            case .float: change(floatLookOf: id) { $0.showsPeek.toggle() }
            }
            return true
        }
    }

    func peek(of source: PeekSource) -> Peek? {
        if let kept = keptPeeks.first(where: { $0.source == source }) { return kept.peek }
        let peek = Peek(source)
        keptPeeks = [(source, peek)] + keptPeeks.prefix(Self.peeksKept - 1)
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
        if openSheetID != pane.openedFor, openSheet?.list.opensPeek == true, openPeekSource != nil {
            pane.openedFor = openSheetID
            if !pane.isPeeking { pane.isPeeking = true }
        }
        if openSheetID == nil, pane.openedFor != nil { pane.openedFor = nil }
        let source = pane.isPeeking ? openPeekSource : nil
        let next = source.flatMap(peek(of:))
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
        readAhead(around: source)
    }

    private func readAhead(around source: PeekSource?) {
        guard let source else {
            peekPane.read = []
            return
        }
        let rows = openSheet?.list.shown ?? []
        let at = rows.firstIndex { $0.run == source.run }
        let around = [source] + [at.map { $0 + 1 }, at.map { $0 - 1 }].compactMap { $0 }.filter(rows.indices.contains).map { PeekSource.item(rows[$0]) }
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
