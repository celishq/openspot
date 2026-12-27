import Foundation

extension SpotsModel {
    func openAttachment() {
        guard !attachments.isOpen else {
            SpotRun.appLog.info("The panel opened again before it had closed, so no spot was asked for an attachment.")
            return runs.panelOpened()
        }
        attachments.isOpen = !isWarming
        _ = attachments.takeHeld()
        let wasOn = attachments.stack.isOn
        let front = isWarming ? nil : host.frontApp
        let feeds = !isWarming && entries.contains { !$0.spot.takingActions.isEmpty }
        let sources = feeds ? entries.filter { $0.spot.isAttachmentSource && !$0.spot.isAttachmentHidden }.stablySorted { $0.spot.order } : []
        endSpread()
        var next = attachments.stack
        next.open(over: front, sources: sources.map { ($0.id, $0.spot.attachmentIcon, $0.spot.triggers.picks(over: front?.id, browsers: config.browsers)) }, at: runs.clock.now())
        if next != attachments.stack { attachments.stack = next }
        hideAttachments()
        if wasOn { updateVisible() }
        watchAttachmentEnd()
        runs.panelOpened(showsToEnd: isWarming, over: front?.id, feedsAttachment: feeds)
    }

    func endAttachmentOpening() {
        attachments.isOpen = false
    }

    func takeAttachment(_ value: Thing, of id: String, until: Date? = nil) {
        guard !attachments.showMotion.isPending else { return attachments.hold((value, id, until)) }
        settle(filled(attachments.stack, with: value, of: id, until: until), motion: .fade)
        watchAttachmentEnd()
    }

    func watchAttachmentEnd() {
        guard !isPanelHidden, let end = attachments.stack.end else { return attachments.end.cancel() }
        attachments.end.after(.seconds(end.timeIntervalSince(runs.clock.now())), leeway: .seconds(1)) { [weak self] in self?.endAttachments() }
    }

    private func endAttachments() {
        var next = attachments.stack
        next.end(at: runs.clock.now())
        settle(next, motion: .fade)
        watchAttachmentEnd()
    }

    func startShowMotion() {
        attachments.showMotion.after(.seconds(attachments.showLength ?? MotionTokens.fadeIn)) { [weak self] in self?.endShowMotion() }
    }

    func endShowMotion() {
        attachments.showMotion.cancel()
        let held = attachments.takeHeld()
        guard !held.isEmpty else { return }
        settle(held.reduce(attachments.stack) { filled($0, with: $1.value, of: $1.id, until: $1.until) }, motion: .fade)
        watchAttachmentEnd()
    }

    func failAttachment(_ failure: Failure, of id: String) {
        let spot = entry(AttachmentChip.spot(of: id))?.spot
        guard spot?.isAttachmentHidden != true else { return }
        var next = attachments.stack
        next.fail(id, Failure(failure.line, fix: failure.fix ?? .settings(.spotOf(AttachmentChip.spot(of: id)))), icon: spot?.attachmentIcon)
        settle(next, motion: .fade)
    }

    private func filled(_ stack: AttachmentStack, with value: Thing, of id: String, until: Date? = nil) -> AttachmentStack {
        var next = stack
        let spot = entry(AttachmentChip.spot(of: id))?.spot
        if spot?.isAttachmentHidden != true, cards.contains(where: { $0.spot.offers(value) }) { next.fill(id, with: value, icon: spot?.attachmentIcon, until: until) } else { next.remove(id) }
        return next
    }

    func endAttachment(of id: String, _ end: ScriptCall.End) {
        guard let chip = attachments.stack.chips.first(where: { $0.source == id }), chip.isLoading else { return }
        switch end {
        case .failed(SpotError.timedOut): failAttachment(Failure(chip.appName.map { "\($0) didn't answer" } ?? "No answer"), of: id)
        case .failed(let error): failAttachment(Failure(runsByID[id]?.failure ?? "", error: error), of: id)
        case .ended: mark(id, .empty(chip.appName.map { "Nothing to attach from \($0)" } ?? "Nothing to attach"))
        case .stopped: break
        }
    }

    func turnAttachment(by step: Int) {
        let isCycling = attachments.stack.layout.isSpread
        spreadAttachment()
        var next = attachments.stack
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
        var next = attachments.stack
        let reading = next.chips.filter(\.isLoading).map(\.source)
        reading.forEach { next.mark($0, .unread) }
        next.leave()
        settle(next, motion: .grow(isOpen: false), cuts: cuts)
        reading.forEach(runs.stopAttach)
    }

    @discardableResult
    func openSourceSettings() -> Bool {
        guard attachments.stack.isOn, openSheetID == nil, let source = attachments.stack.selectedChip?.spot else { return false }
        return openSettings(at: .spotOf(source))
    }

    private func mark(_ id: String, _ state: AttachmentChip.State) {
        var next = attachments.stack
        next.mark(id, state)
        settle(next, motion: .fade)
    }

    public func pressAttachment() {
        asOnePress {
            guard openSheetID == nil, !isArranging, !attachments.stack.chips.isEmpty else { return }
            turnAttachment(by: 1)
        }
    }

    private func settle(_ stack: AttachmentStack, motion: PanelMotion?, cuts: Bool = false) {
        let now = runs.clock.now()
        var next = posed(stack, at: now)
        guard next != attachments.stack else { return }
        let turns = attachments.stack.isOn != next.isOn || attachments.stack.selectedChip != next.selectedChip
        let motion = isShown && !cuts ? motion : nil
        if let motion, next.layout != attachments.stack.layout { next.motion.start(lasting: host.length(of: motion), at: now) }
        change(motion, {
            attachments.stack = next
            guard turns else { return }
            cardPick = .first
            showVisible()
            showChipMenu()
        })
        watchPose()
        hideAttachments()
    }

    private func posed(_ stack: AttachmentStack, at now: Date) -> AttachmentStack {
        var next = stack
        guard !next.motion.isMoving(at: now) else { return next }
        next.motion.land()
        next.place()
        return next
    }

    private func watchPose() {
        guard let end = attachments.stack.motion.end else { return attachments.pose.stop() }
        attachments.pose.wait(until: end) { [weak self] in
            guard let self else { return }
            placeAttachment(attachments.stack, .move)
        }
    }

    func chipMenuTarget(in stack: AttachmentStack? = nil) -> Target? {
        let stack = stack ?? attachments.stack
        guard stack.isOn, let chip = stack.selectedChip, let source = entry(chip.spot) else { return nil }
        return Target(entry: source, chip: chip)
    }

    func showChipMenu() {
        guard openSheetID == nil, !isArranging, let target = chipMenuTarget(), target.chip?.isLoading != true else {
            if isChipMenu { closeMenu() }
            return
        }
        guard let session = menuSession, session.phase != .closing, isChipMenu else { return openMenu(on: target) }
        guard session.target.chip != target.chip || session.target.entry.id != target.entry.id, let menu = actionMenu(on: target) else { return }
        var next = ActionMenuSession(menu: menu, target: target)
        next.phase = session.phase
        next.menu.holdsOption = session.menu.holdsOption
        menuSession = next
    }

    func give(_ value: Thing, to id: String, by offer: TakingAction, while holds: @escaping @MainActor () -> Bool = { true }, failing: @escaping @MainActor (String) -> Void) {
        guard !value.isWhole else { return hand(value, to: id, by: offer) }
        let board = runs.api?.mac.clipboard
        Task { [weak self] in
            let whole = await Task.detached { Result { offer.takesPipe ? (value, try value.stream(from: board)) : (try value.whole(from: board), nil) } }.value
            guard let self else { return }
            asOnePress {
                guard holds() else { return }
                switch whole {
                case .success(let (whole, stream)): hand(whole, stream: stream, to: id, by: offer)
                case .failure(let error): failing(SpotError.reason(of: error))
                }
            }
        }
    }

    private func hand(_ value: Thing, stream: (any ByteStream)? = nil, to id: String, by offer: TakingAction) {
        let press = Press(offer.source)
        if !press.closes, entry(id)?.spot.places.isEmpty == true { return work(on: value, stream: stream, in: id, by: offer) }
        if !press.closes {
            runsByID[id]?.take(subject: value, of: offer, stream: stream)
            guard isShown else {
                leaveAttachment()
                return presentSheet(of: id) { showWindow() }
            }
            return presentSheet(of: id, landed: { [weak self] isOpen in self?.leaveAttachment(cuts: isOpen) })
        }
        leaveAttachment()
        close(on: press, shutsHub: true) { runsByID[id]?.run(offer, with: value, stream: stream, as: press) }
    }

    private func work(on value: Thing, stream: (any ByteStream)?, in id: String, by offer: TakingAction) {
        leaveAttachment()
        let wait = waitLine.start(offer.source.wait, or: "Loading")
        runsByID[id]?.run(offer, with: value, stream: stream) { [weak self] in self?.waitLine.end(wait) }
    }

    func takeTab(back: Bool) -> Bool? {
        if handRow() { return true }
        guard openSheetID == nil, !isArranging else { return nil }
        if searchPane.slash != nil { return completeSlash() }
        if handSearchRow() { return true }
        guard !attachments.stack.chips.isEmpty else { return nil }
        turnAttachment(by: back ? -1 : 1)
        return true
    }

    private func handRow() -> Bool {
        guard let id = openSheetID, !isArranging, let value = openItems?.selectedItem.flatMap(Thing.init(row:)), cards.contains(where: { $0.spot.offers(value) }) else { return false }
        closeSheet(moving: true)
        attach(value, of: id)
        return true
    }

    private func handSearchRow() -> Bool {
        guard let entry = selectedEntry, searchRow(of: entry) != nil, let value = entry.item.flatMap(Thing.init(row:)), cards.contains(where: { $0.spot.offers(value) }) else { return false }
        query = ""
        attach(value, of: entry.spot.id)
        return true
    }

    private func attach(_ value: Thing, of id: String) {
        var next = attachments.stack
        next.fill(id, with: value, icon: entry(id)?.spot.attachmentIcon)
        next.select(id)
        next.spread()
        settle(next, motion: .grow(isOpen: true))
    }

    var attachmentHint: HintWords.Group? {
        guard openSheetID == nil, !isArranging, !attachments.stack.chips.isEmpty, !attachments.stack.isOn, attachments.stack.layout.isQuiet else { return nil }
        return HintWords.Group(key: "⇥", words: "Attach")
    }

    func hideAttachments() {
        attachments.hide(for: query)
    }

    func runChipFix() {
        guard case .failed(let failure) = attachments.stack.selectedChip?.state, let fix = failure.fix else { return }
        run(fix)
    }

    func spreadAttachment() {
        attachments.spread.after(attachments.stack.pause) { [weak self] in self?.foldAttachment() }
    }

    func endSpread() {
        attachments.spread.cancel()
    }

    private func placeAttachment(_ stack: AttachmentStack, _ motion: PanelMotion?) {
        let now = runs.clock.now()
        var next = posed(stack, at: now)
        guard next != attachments.stack else { return }
        guard let motion, isShown, next.layout != attachments.stack.layout else {
            attachments.stack = next
            watchPose()
            return hideAttachments()
        }
        next.motion.start(lasting: host.length(of: motion), at: now)
        change(motion, { attachments.stack = next })
        watchPose()
        hideAttachments()
    }

    private func foldAttachment() {
        endSpread()
        var next = attachments.stack
        next.fold()
        placeAttachment(next, .grow(isOpen: false))
    }
}
