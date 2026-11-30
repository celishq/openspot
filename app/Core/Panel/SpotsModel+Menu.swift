import Foundation

extension SpotsModel {
    public func dragMenu(to point: CGPoint) {
        if let row = menuRow(at: point) { self.point(at: .menuRow(row)) }
    }

    public func releaseMenu(at point: CGPoint) {
        asOnePress {
            if let row = menuRow(at: point) { pressMenu(row: row) }
        }
    }

    private func menuRow(at point: CGPoint) -> Int? {
        guard let menu, let frame = menuFrame else { return nil }
        return frame.row(at: point, of: menu)
    }

    public var menu: ActionMenu? {
        get { menuSession?.phase == .closing ? nil : menuSession?.menu }
        set {
            guard let newValue, menu != nil else { return }
            menuSession?.menu = newValue
            placeSubmenu()
        }
    }

    func placeSubmenu() {
        var row: CGRect?
        if let menu, let submenu = menu.submenu, let frame = menuFrame, menuSession?.phase != .closing {
            row = frame.rowRect(submenu.parent, of: menu)
        }
        guard row != menuSession?.submenuRow else { return }
        menuSession?.submenuRow = row
        if let row, let menu, let frame = menuFrame {
            host.showSubmenu(beside: row, of: frame.rect(of: menu))
        } else {
            host.hideSubmenu()
        }
    }

    public func pointSubmenu(row: Int) {
        menu?.pointSubmenu(at: row)
    }

    public func pressSubmenu(row: Int) {
        asOnePress {
            menu?.pointSubmenu(at: row)
            pressMenu()
        }
    }

    public var menuTarget: Target? {
        menu == nil ? nil : menuSession?.target
    }

    public func placeMenu(_ frame: ActionMenuFrame) {
        guard menu != nil, frame != menuFrame else { return }
        menuFrame = frame
        if menuSession?.phase != .opening { fitMenuContent() }
        placeSubmenu()
    }

    func followGridScroll() {
        if menuSession != nil, menuScroll != gridScroll { menuScroll = gridScroll }
    }

    public var menuCard: CGRect? {
        if isChipMenu { return Self.chipAnchor }
        guard openSheetID == nil, let placement = placements.first(where: { $0.index == selected }) else { return nil }
        let origin = SpotTokens.gridOrigin(scrollOffset: menuScroll)
        let card = placement.rect.offsetBy(dx: origin.x, dy: origin.y)
        let width = SpotTokens.width(columns: placement.size.columns) * MotionTokens.focusedScale
        let height = SpotTokens.height(rows: placement.size.rows) * MotionTokens.focusedScale
        return CGRect(x: card.midX - width / 2, y: card.midY - height / 2, width: width, height: height)
    }

    static var chipArea: CGRect {
        let field = SpotTokens.fieldRect(room: 0)
        let width = SpotTokens.attachmentStack(count: AttachmentStack.pile) + SpotTokens.padding
        return CGRect(x: field.maxX - width, y: field.minY, width: width, height: field.height)
    }

    static var chipAnchor: CGRect {
        let field = SpotTokens.fieldRect(room: 0)
        return CGRect(x: field.midX, y: field.minY, width: field.maxX - field.midX, height: field.height)
    }

    private func fitMenuContent() {
        let height = menuFrame.map { $0.rect.maxY + SpotTokens.halo + SpotTokens.hintBlock } ?? 0
        if height != menuContentHeight { menuContentHeight = height }
    }

    public func searchMenu(_ text: String) {
        asOnePress {
            menu?.search(text)
        }
    }

    public func openMenu(at point: CGPoint) {
        asOnePress {
            if openSheetID == nil, !isEditing, !attachments.chips.isEmpty, Self.chipArea.contains(point) {
                return attachments.isOn ? showChipMenu() : turnAttachment(by: 1)
            }
            let origin = SpotTokens.gridOrigin()
            guard openSheetID == nil, !isEditing, let id = card(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y)), let index = visible.firstIndex(where: { $0.id == id }) else { return }
            selected = index
            if let target { openMenu(on: target) }
        }
    }

    func openMenu(on target: Target) {
        var answers = HookAnswers()
        menuSession = actionMenu(on: target, answers: &answers, asks: true).map { ActionMenuSession(menu: $0, target: target, answers: answers) }
        foldMenuFoot()
        host.nextFrame { [weak self] in
            guard let self, menuSession?.phase == .opening else { return }
            change(.grow(isOpen: true), {
                self.menuSession?.phase = .open
                self.fitMenuContent()
            }, completion: { [weak self] in
                if self?.menuSession?.phase == .open { self?.menuSession?.phase = .settled }
            })
        }
    }

    func actionMenu(on target: Target) -> ActionMenu? {
        var none = HookAnswers()
        return actionMenu(on: target, answers: &none, asks: false)
    }

    private func actionMenu(on target: Target, answers: inout HookAnswers, asks: Bool) -> ActionMenu? {
        if let chip = target.waiting {
            let fix: [CommandAction] = if case .failed(let failure) = chip.state, let fix = failure.fix { [.fix(fix.title)] } else { [] }
            return ActionMenu(spot: target.entry.spot, item: nil, showsOpen: false, showsOwn: false, extras: fix, head: AttachmentDetails(headState: chip), openHead: AttachmentDetails(openHeadState: chip))
        }
        if let value = target.chip {
            return ActionMenu(spot: target.entry.spot, item: nil, showsOpen: false, showsOwn: false, extras: takes(of: value, from: target.entry.spot.id, limit: .max), head: AttachmentDetails(head: value), openHead: value.details.isEmpty ? AttachmentDetails(openHead: value) : nil)
        }
        let isOpenList = openSheetID == target.entry.id
        return ActionMenu(
            spot: target.entry.spot,
            item: target.item,
            showsOpen: !isOpenList || target.item != nil,
            extras: extras(on: target),
            offered: offered(on: target, answers: &answers, asks: asks)
        )
    }

    func extras(on target: Target) -> [CommandAction] {
        if openSheetID != nil, let item = target.item {
            let playback: [CommandAction] = if isPeeking, case .video = peek?.look { [.playback(isPlaying: !isPeekPaused)] } else { [] }
            return (peek(of: item) == nil ? [] : [.peek]) + playback + PeekAct.actions(of: item.peek) + takes(of: item, from: target.entry.spot.id)
        }
        let hides: [CommandAction] = searchRow(of: selectedEntry) == nil ? [] : [.hide]
        guard openSheetID == nil, target.item == nil else { return hides + (target.item.map { takes(of: $0, from: target.entry.spot.id) } ?? []) }
        let spot = target.entry.spot
        let opens: [CommandAction] = spot.keepsHistory ? [.open] : []
        let history: [CommandAction] = sheets[Self.timelineSpot] != nil && spot.id != Self.timelineSpot ? [.history] : []
        let commands = spot.opensToKeys || spot.soleCommand != nil ? [] : spot.commands.map(CommandAction.command)
        return opens + history + commands + hides
    }

    private func takes(of item: SpotItem, from id: String) -> [CommandAction] {
        Subject(row: item).map { takes(of: $0, from: id, limit: Self.handOffLimit) } ?? []
    }

    private func takes(of value: Subject, from id: String, limit: Int) -> [CommandAction] {
        indexSpots()
        return commands.handOffs(of: value, matching: nil, limit: limit == .max ? limit : limit + 1, order: actionOrder(of: value)).filter { $0.spot != id }.prefix(limit).map { CommandAction.take($0.action, by: $0.spot) }
    }

    func holdOption(_ isHeld: Bool) {
        guard var menu, menu.holdsOption != isHeld else { return }
        menu.holdsOption = isHeld
        self.menu = menu
    }

    var menuThing: Subject? {
        guard let target = menuTarget else { return nil }
        return target.chip ?? target.item.flatMap(Subject.init(row:))
    }

    func putFirst() {
        guard let menu, menu.putsFirst, case .take(let spot, let name)? = menu.selectedRow?.action?.kind, let value = menuThing else { return }
        let id = ActionOrder.id(of: name, in: spot)
        let rest = actionOrder(of: value).filter { $0 != id }
        try? write(.rest) { $0.order(actions: [id] + (rest.contains(ActionOrder.others) ? rest : rest + [ActionOrder.others]), for: value.type) }
    }

    func actionOrder(of value: Subject) -> [String] {
        actionOrder(of: value.type)
    }

    func offered(on target: Target, answers: inout HookAnswers, asks: Bool) -> [OfferedAction] {
        guard openSheetID == nil, target.item == nil, let origin = origin(of: target.entry.spot) else { return [] }
        let word = OfferedAction.originWords.first { $0.value == origin }?.key ?? ""
        var shown: [OfferedAction] = []
        let deadline = DispatchTime.now() + runs.frameWait
        for spot in sheets.values.lazy.map(\.spot).filter({ !$0.offeredActions.isEmpty }).sorted(by: { $0.id < $1.id }) {
            var hidden: [String] = []
            for offer in spot.offeredActions {
                let id = offer.action.id
                let shows = offer.fits(origin) && !hidden.contains { id.hasPrefix($0 + ".") }
                    && (offer.when == nil || answer(of: offer, by: spot, on: target, origin: word, until: deadline, answers: &answers, asks: asks)?.isEmpty == false)
                if shows { shown.append(offer) } else { hidden.append(id) }
            }
        }
        return shown
    }

    private func answer(
        of offer: OfferedAction, by spot: Spot, on target: Target, origin: String, until deadline: DispatchTime, answers: inout HookAnswers, asks: Bool
    ) -> String? {
        guard let handler = offer.when else { return nil }
        if let text = answers.text(of: offer, in: spot.id) { return text }
        guard asks else { return nil }
        let card = target.entry.id
        let now = runs.answer(handler, of: spot, card: card, origin: origin, until: deadline) { [weak self] text in
            guard !text.isEmpty, let self, let session = menuSession, session.phase != .closing, session.target.entry.id == card, session.menu.parent == nil,
                  session.answers.text(of: offer, in: spot.id) == nil else { return }
            var answers = session.answers
            answers.keep(text, of: offer, in: spot.id)
            remake(session, answers: &answers)
        }
        if let now { answers.keep(now, of: offer, in: spot.id) }
        return now
    }

    func remake(_ session: ActionMenuSession, answers: inout HookAnswers) {
        guard var menu = actionMenu(on: session.target, answers: &answers, asks: false) else { return }
        menu.search(session.menu.query)
        menu.holdsOption = session.menu.holdsOption
        if let action = session.menu.selectedRow?.action { menu.select(action) }
        menuSession?.answers = answers
        menuSession?.menu = menu
    }

    func origin(of spot: Spot) -> SpotOrigin? {
        if spot.fault != nil { return .mine }
        guard spot.host == nil else { return nil }
        if spot.isBuiltIn { return .builtIn }
        return folder.isCore(spot) ? .core : .mine
    }

    public func run(_ action: CommandAction, offeredBy owner: String, on target: Target) {
        if action.after == .close {
            closeMenu()
            if isShown { host.dismiss() }
        }
        sheets[owner]?.run(action, item: SpotItem(title: target.entry.state.title, run: target.entry.id)) { [weak self] in
            guard let self, flow.current == nil || transition.id != nil else { return }
            closeMenu()
        }
    }

    public func closeMenu(keepsFoot: Bool = false, leavesChip: Bool = true) {
        asOnePress {
            guard menu != nil else { return }
            let leaves = leavesChip && menuSession?.target.isChip == true && attachments.isOn
            defer { if leaves { leaveAttachment() } }
            if menuSession?.submenuRow != nil {
                menuSession?.submenuRow = nil
                host.hideSubmenu()
            }
            change(.grow(isOpen: false), {
                menuSession?.phase = .closing
                if !keepsFoot, menuContentHeight != 0 { menuContentHeight = 0 }
            }, completion: { [weak self] in
                guard self?.menuSession?.phase == .closing else { return }
                self?.menuSession = nil
                self?.foldMenuFoot()
            })
        }
    }

    private func cutMenu() {
        if menuSession?.submenuRow != nil { host.hideSubmenu() }
        snap {
            menuSession = nil
            if menuContentHeight != 0 { menuContentHeight = 0 }
        }
    }

    private func foldMenuFoot() {
        guard menuSession == nil, menuContentHeight != 0 else { return }
        change(.grow(isOpen: false), { menuContentHeight = 0 })
    }

    public func pressMenu(row: Int) {
        asOnePress {
            guard let menu, menu.shown.indices.contains(row) else { return }
            guard menu.shown[row].children.isEmpty else { return point(at: .menuRow(row)) }
            _ = self.menu?.back()
            self.menu?.move(by: row - menu.selected)
            putFirst()
            pressMenu()
        }
    }

    public func pressMenuHead() {
        asOnePress {
            guard menu?.openHead != nil else { return }
            menu?.selectHead()
            pressMenu()
        }
    }

    func pressMenu() {
        if menu?.isHeadSelected == true, let isOpen = menu?.isHeadOpen {
            return change(.grow(isOpen: !isOpen)) { menu?.toggleHead() }
        }
        let isRunning = menu?.selectedRow.map { act(of: $0) != nil } ?? false
        guard let row = menu?.press(isRunning: isRunning), let target = menuTarget else { return }
        if let action = row.action, let owner = row.owner {
            return run(action, offeredBy: owner, on: target)
        }
        if let action = row.action, case .take = action.kind, action.after == .stay, target.chip != nil {
            cutMenu()
        } else {
            closeMenu(leavesChip: false)
        }
        if let action = row.action {
            run(action, on: target)
        } else if let item = target.item {
            pick(item, of: target.entry)
        } else {
            run(target.entry)
        }
    }
}
