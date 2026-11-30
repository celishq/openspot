import Foundation

extension SpotsModel {
    func openAttachment() {
        guard !isAttachmentOpen else { return runs.panelOpened() }
        isAttachmentOpen = !isWarming
        heldArrivals = []
        let wasOn = attachments.isOn
        let front = isWarming ? nil : host.frontApp
        let feeds = !isWarming && entries.contains { !$0.spot.handOffs.isEmpty }
        let sources = feeds ? entries.filter { $0.spot.isAttachmentSource && !$0.spot.isAttachmentHidden }.stablySorted { $0.spot.order } : []
        endSpread()
        var next = attachments
        next.open(over: front, sources: sources.map { ($0.id, $0.spot.attachmentLook, $0.spot.triggers.picks(over: front?.bundleID, browsers: config.browsers)) })
        if next != attachments { attachments = next }
        hideAttachments()
        if wasOn { updateVisible() }
        runs.panelOpened(showsToEnd: isWarming, over: front?.bundleID, feedsAttachment: feeds)
    }

    func takeAttachment(_ value: Subject, of id: String) {
        guard showMotion == nil else {
            heldArrivals.removeAll { $0.id == id }
            return heldArrivals.append((value, id))
        }
        settle(filled(attachments, with: value, of: id), motion: .fade)
    }

    func startShowMotion() {
        showMotion?.cancel()
        let length = showLength ?? MotionTokens.fadeIn
        showMotion = Task { [weak self] in
            try? await Task.sleep(for: .seconds(length), tolerance: .seconds(length / 10))
            guard !Task.isCancelled else { return }
            self?.endShowMotion()
        }
    }

    func endShowMotion() {
        showMotion?.cancel()
        showMotion = nil
        let held = heldArrivals
        heldArrivals = []
        guard !held.isEmpty else { return }
        settle(held.reduce(attachments) { filled($0, with: $1.value, of: $1.id) }, motion: .fade)
    }

    func failAttachment(_ failure: Failure, of id: String) {
        let spot = entry(AttachmentChip.spot(of: id))?.spot
        guard spot?.isAttachmentHidden != true else { return }
        var next = attachments
        next.fail(id, Failure(failure.line, fix: failure.fix ?? .settings(.spotOf(AttachmentChip.spot(of: id)))), look: spot?.attachmentLook)
        settle(next, motion: .fade)
    }

    private func filled(_ stack: AttachmentStack, with value: Subject, of id: String) -> AttachmentStack {
        var next = stack
        let spot = entry(AttachmentChip.spot(of: id))?.spot
        if spot?.isAttachmentHidden != true, cards.contains(where: { $0.spot.offers(value) }) { next.fill(id, with: value, look: spot?.attachmentLook) } else { next.remove(id) }
        return next
    }

    func endAttachment(of id: String, _ end: ScriptCall.End) {
        guard let chip = attachments.chips.first(where: { $0.source == id }), chip.isLoading else { return }
        switch end {
        case .failed(SpotError.timedOut): failAttachment(Failure(chip.appName.map { "\($0) didn't answer" } ?? "No answer"), of: id)
        case .failed(let error): failAttachment(Failure(sheets[id]?.failure ?? "", error: error), of: id)
        case .ended: mark(id, .empty(chip.appName.map { "Nothing to attach from \($0)" } ?? "Nothing to attach"))
        case .stopped: break
        }
    }

    func turnAttachment(by step: Int) {
        let isCycling = attachments.layout.isSpread
        spreadAttachment()
        var next = attachments
        next.spread()
        let isStill = !next.turn(by: step) && isCycling
        let read = next.selectedChip.flatMap { !$0.isRead && entry($0.spot)?.spot.triggers.pick != nil ? $0 : nil }
        if let read { next.mark(read.source, .loading) }
        settle(next, motion: isStill ? nil : .grow(isOpen: true))
        guard let read else { return }
        runs.pickAttachment(read.spot, over: read.app) { [weak self] end in self?.endAttachment(of: read.source, end) }
    }

    func leaveAttachment(cuts: Bool = false) {
        endSpread()
        var next = attachments
        let reading = next.chips.filter(\.isLoading).map(\.source)
        reading.forEach { next.mark($0, .unread) }
        next.leave()
        settle(next, motion: .grow(isOpen: false), cuts: cuts)
        reading.forEach(runs.stopAttach)
    }

    @discardableResult
    func openSourceSettings() -> Bool {
        guard attachments.isOn, openSheetID == nil, let source = attachments.selectedChip?.spot else { return false }
        return openSettings(at: .spotOf(source))
    }

    private func mark(_ id: String, _ state: AttachmentChip.State) {
        var next = attachments
        next.mark(id, state)
        settle(next, motion: .fade)
    }

    public func pressAttachment() {
        asOnePress {
            guard openSheetID == nil, !isEditing, !attachments.chips.isEmpty else { return }
            turnAttachment(by: 1)
        }
    }

    private func settle(_ stack: AttachmentStack, motion: PanelMotion?, cuts: Bool = false) {
        var next = stack
        if !next.isMoving { next.place() }
        guard next != attachments else { return }
        let turns = attachments.isOn != next.isOn || attachments.selectedChip != next.selectedChip
        let shown = turns ? shownDetails(of: query, in: next) : details
        let motion = isShown && !cuts ? detailsMotion(to: shown, else: motion) : nil
        let moves = !next.isMoving && motion != nil && next.layout != attachments.layout
        if moves { next.isMoving = true }
        change(motion, {
            attachments = next
            guard turns else { return }
            takeDetails(shown)
            selected = 0
            showVisible()
            showChipMenu()
        }) { [weak self] in
            guard moves, var landed = self?.attachments else { return }
            landed.isMoving = false
            self?.placeAttachment(landed, .move)
        }
        hideAttachments()
    }

    func chipMenuTarget(in stack: AttachmentStack? = nil) -> Target? {
        let stack = stack ?? attachments
        guard stack.isOn, let chip = stack.selectedChip, let source = entry(chip.spot) else { return nil }
        return chip.value.map { Target(entry: source, chip: $0) } ?? Target(entry: source, waiting: chip)
    }

    func showChipMenu() {
        guard openSheetID == nil, !isEditing, let target = chipMenuTarget() else {
            if menuSession?.target.isChip == true { closeMenu(leavesChip: false) }
            return
        }
        guard let session = menuSession, session.phase != .closing, session.target.isChip else { return openMenu(on: target) }
        guard !session.target.showsSameChip(as: target), let menu = actionMenu(on: target) else { return }
        var next = ActionMenuSession(menu: menu, target: target)
        next.phase = session.phase
        next.menu.holdsOption = session.menu.holdsOption
        menuSession = next
        if isPeeking { takePeek() }
    }

    func give(to entry: Entry) {
        guard let chip = attachments.selectedChip, let value = chip.value, let key = confirmKey(of: entry), let id = entry.item?.run else { return }
        guard let offer = entry.spot.handOffs.first(where: { $0.name == id && $0.fits(value) }) else { return }
        if offer.confirm != nil, confirming != key { return confirming = key }
        confirming = nil
        give(value, to: entry.spot.id, by: offer, while: { [weak self] in self?.attachments.selectedChip?.source == chip.source }) { [weak self] failure in
            self?.failAttachment(Failure(failure), of: chip.source)
        }
    }

    func give(_ value: Subject, to id: String, by offer: HandOff, while holds: @escaping @MainActor () -> Bool = { true }, failing: @escaping @MainActor (String) -> Void) {
        guard !value.isWhole else { return hand(value, to: id, by: offer) }
        let board = runs.api?.mac.clipboard
        Task { [weak self] in
            let whole = await Task.detached { Result { try value.whole(from: board) } }.value
            guard let self else { return }
            asOnePress {
                guard holds() else { return }
                switch whole {
                case .success(let whole): hand(whole, to: id, by: offer)
                case .failure(let error): failing((error as? SpotError)?.reason ?? error.localizedDescription)
                }
            }
        }
    }

    private func hand(_ value: Subject, to id: String, by offer: HandOff) {
        if offer.after == .stay {
            sheets[id]?.take(subject: value)
            guard isShown else {
                leaveAttachment()
                return presentSheet(of: id) { showPanel() }
            }
            return presentSheet(of: id, landed: { [weak self] isOpen in self?.leaveAttachment(cuts: isOpen) })
        }
        leaveAttachment()
        if !offer.isDrop, isShown { host.dismiss() }
        sheets[id]?.run(offer, with: value)
        if offer.isDrop { settleGive(on: id) }
    }

    func confirmKey(of entry: Entry) -> GlobalKey? {
        guard entry.role == .action, let run = entry.item?.run else { return nil }
        return GlobalKey(spot: entry.spot.id, act: .command(run), trigger: .shake)
    }

    func takeTab(back: Bool) -> Bool? {
        if handRow() { return true }
        guard openSheetID == nil, !isEditing else { return nil }
        if slash != nil { return completeSlash() }
        if handSearchRow() { return true }
        guard !attachments.chips.isEmpty else { return nil }
        turnAttachment(by: back ? -1 : 1)
        return true
    }

    private func handRow() -> Bool {
        guard let id = openSheetID, !isEditing, let value = openItems?.selectedItem.flatMap(Subject.init(row:)), cards.contains(where: { $0.spot.offers(value) }) else { return false }
        closeSheet(moving: true)
        attach(value, of: id)
        return true
    }

    private func handSearchRow() -> Bool {
        guard let entry = selectedEntry, searchRow(of: entry) != nil, let value = entry.item.flatMap(Subject.init(row:)), cards.contains(where: { $0.spot.offers(value) }) else { return false }
        query = ""
        attach(value, of: entry.spot.id)
        return true
    }

    private func attach(_ value: Subject, of id: String) {
        var next = attachments
        next.fill(id, with: value, look: entry(id)?.spot.attachmentLook)
        next.select(id)
        next.spread()
        settle(next, motion: .grow(isOpen: true))
    }

    var chipTarget: Target? {
        guard content == .attachment, openSheetID == nil, let chip = attachments.selectedChip, let value = chip.value, let source = entry(chip.spot) else { return nil }
        return Target(entry: source, chip: value)
    }

    var attachmentHint: String? {
        guard openSheetID == nil, !isEditing, !attachments.chips.isEmpty else { return nil }
        guard attachments.isOn else { return attachments.layout.isQuiet ? "⇥ Attach" : nil }
        let run = waitingWords.map { "⏎ \($0)" } ?? selectedEntry.map { "⏎ \($0.state.title)" }
        let actions = chipTarget == nil ? nil : "\(ActionMenu.key) Actions"
        return [run, "⇥ Next", "⌘⏎ Settings", actions, "Esc Leave"].compactMap { $0 }.joined(separator: "   ")
    }

    func hideAttachments() {
        hideAttachments(for: query)
    }

    func hideAttachments(for query: String) {
        let isHidden = attachments.selected == nil && !query.isEmpty
        guard isAttachmentHidden != isHidden else { return }
        isAttachmentHidden = isHidden
    }

    func showsAttachment(of query: String, in stack: AttachmentStack? = nil) -> Bool {
        (stack ?? attachments).isOn && !isEditing && !query.trimmingCharacters(in: .whitespaces).hasPrefix("/")
    }

    func attachmentRows() -> [Entry] {
        let text = query.trimmingCharacters(in: .whitespaces)
        if let chip = attachments.selectedChip, case .failed(let failure) = chip.state, let fix = failure.fix, text.isEmpty, let source = entry(chip.spot) {
            return [Entry(spot: source.spot, item: SpotItem(title: fix.title, run: "", picture: .symbol("gearshape")), role: .fix)]
        }
        guard let chip = attachments.selectedChip, entry(chip.spot) != nil, let value = chip.value else { return [] }
        let search = text.isEmpty ? nil : runs.search(of: text)
        return commands.handOffs(of: value, matching: search, limit: Self.handOffLimit, order: actionOrder(of: value)).compactMap { row in
            entry(row.spot).map { Entry(spot: $0.spot, item: SpotItem(title: row.action.title, run: row.action.name, picture: Icon(text: row.action.icon)), role: .action, detail: row.action.detail) }
        }
    }

    static let handOffLimit = 5

    func runChipFix() {
        guard case .failed(let failure) = attachments.selectedChip?.state, let fix = failure.fix else { return }
        run(fix)
    }

    func spreadAttachment() {
        attachmentWatch?.cancel()
        let pause = attachments.pause
        attachmentWatch = Task { [weak self] in
            try? await Task.sleep(for: pause, tolerance: pause / 10)
            guard !Task.isCancelled else { return }
            self?.foldAttachment()
        }
    }

    func endSpread() {
        attachmentWatch?.cancel()
        attachmentWatch = nil
    }

    private func placeAttachment(_ stack: AttachmentStack, _ motion: PanelMotion?) {
        var next = stack
        if !next.isMoving { next.place() }
        guard next != attachments else { return }
        guard let motion, isShown, next.layout != attachments.layout else {
            attachments = next
            return hideAttachments()
        }
        next.isMoving = true
        change(motion, { attachments = next }) { [weak self] in
            guard var landed = self?.attachments else { return }
            landed.isMoving = false
            self?.placeAttachment(landed, .move)
        }
        hideAttachments()
    }

    private func foldAttachment() {
        endSpread()
        var next = attachments
        next.fold()
        placeAttachment(next, .grow(isOpen: false))
    }
}
