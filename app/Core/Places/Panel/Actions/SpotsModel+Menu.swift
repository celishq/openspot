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
        if let row, menu != nil, let frame = menuFrame {
            host.showSubmenu(beside: row, of: frame, in: menuHome)
        } else {
            host.hideSubmenu()
        }
    }

    public var menuHome: MenuHome {
        menuFloat.map(MenuHome.float) ?? (isHubOpen ? .hub : .panel)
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
        if menuSession?.phase != .opening, menuSession?.target.home == .panel { fitMenuContent() }
        placeSubmenu()
    }

    func followPanelScroll() {
        if menuSession != nil, menuScroll != panelScroll { menuScroll = panelScroll }
    }

    public var menuCard: CGRect? {
        if isChipMenu { return AttachmentLayout.anchor }
        if isHubOpen, let row = hub.session.menuRow { return row }
        guard openSheetID == nil, let placement = selectedPlacement else { return nil }
        let origin = panelOrigin(scrollOffset: menuScroll)
        let card = placement.rect.offsetBy(dx: origin.x, dy: origin.y)
        let width = SpotTokens.width(columns: placement.size.columns) * MotionTokens.focusedScale
        let height = SpotTokens.height(rows: placement.size.rows) * MotionTokens.focusedScale
        let scale = menuHome == .hub ? hub.pane.scale : 1
        return CGRect(x: (card.midX - width / 2) * scale, y: (card.midY - height / 2) * scale, width: width * scale, height: height * scale)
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

    public func leaveNumber() {
        asOnePress {
            menu?.leaveNumber()
        }
    }

    public func openMenu(at point: CGPoint) {
        asOnePress {
            if openSheetID != nil { return openMenuOnHoveredItem() }
            if !isArranging, !attachments.stack.chips.isEmpty, AttachmentLayout.area.contains(point) {
                return attachments.stack.isOn ? showChipMenu() : turnAttachment(by: 1)
            }
            guard !isArranging, let id = card(at: inPanel(point)), let index = visible.firstIndex(where: { $0.id == id }) else { return }
            selection = .card(index)
            if let target { openMenu(on: target) }
        }
    }

    public func opensMenu(inFloat id: String) -> Bool {
        asOnePress {
            guard let run = runsByID[id], let entry = card(id: id) else { return false }
            let item = run.list.shown.first { $0.run == hoveredItem }
            if let item { run.list.select(run: item.run) }
            openMenu(on: Target(entry: entry, item: item ?? run.targetItem, of: run, isAlone: item != nil, in: .float))
            return menu != nil
        }
    }

    private func openMenuOnHoveredItem() {
        guard !isArranging, let run = hoveredItem, let entry = openEntry, let sheet = openSheet, let item = sheet.list.shown.first(where: { $0.run == run }) else { return }
        sheet.list.select(run: run)
        openMenu(on: Target(entry: entry, item: item, of: sheet, isAlone: true))
    }

    func openMenu(on target: Target) {
        var answers = HookAnswers()
        menuSession = actionMenu(on: target, answers: &answers, asks: true).map { ActionMenuSession(menu: $0, target: target, phase: target.home == .float ? .settled : .opening, answers: answers) }
        foldMenuFoot()
        use(target.entry.spot.id)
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
        if let files = target.files {
            let spot = target.entry.spot
            return ActionMenu(spot: spot, showsOpen: false, showsOwn: false, extras: spot.dropActions(files).map { CommandAction.take($0, by: spot.id) }, head: ThingHead(files))
        }
        if let chip = target.chip {
            guard let value = chip.value else {
                let fix: [CommandAction] = if case .failed(let failure) = chip.state, let fix = failure.fix { [.fix(fix.title)] } else { [] }
                return ActionMenu(spot: target.entry.spot, showsOpen: false, showsOwn: false, extras: fix, head: ThingHead(chip))
            }
            return ActionMenu(spot: target.entry.spot, showsOpen: false, showsOwn: false, extras: takes(of: value, from: target.entry.spot.id) + (hasSettings(target.entry) ? [.settings] : []), head: ThingHead(value))
        }
        let isOpenList = target.home == .float ? runs.floating.contains(target.entry.id) : openSheetID(over: target) == target.entry.id
        return ActionMenu(
            spot: target.entry.spot,
            items: target.rows,
            showsOpen: target.picked.isEmpty && (!isOpenList || target.item != nil),
            extras: extras(on: target),
            offered: offered(on: target, answers: &answers, asks: asks),
            searchOnly: hubActions(on: target) + sorts(on: target),
            locked: Set(access.locks[target.entry.spot.id]?.actions.keys.map(\.self) ?? [])
        )
    }

    private func openSheetID(over target: Target) -> String? {
        target.home == .panel ? openSheetID : nil
    }

    private func hubActions(on target: Target) -> [CommandAction] {
        guard isHubOpen, hub.session.menuRow != nil, openSheetID(over: target) == nil, target.item == nil, hub.own.contains(where: { $0.id == target.entry.id }) else { return [] }
        return [.showInStore, .reset]
    }

    private func sorts(on target: Target) -> [CommandAction] {
        guard target.chip == nil, let run = runsByID[target.entry.id], target.home == .float ? run.isFloating : openSheetID(over: target) == target.entry.id,
              let columns = run.list.columns, columns.sort != nil else { return [] }
        return CommandAction.sorts(columns)
    }

    func extras(on target: Target) -> [CommandAction] {
        if target.isSeveral { return hasSettings(target.entry) ? [.settings] : [] }
        if target.home == .float, let item = target.item {
            return (peek(of: .item(item)) == nil ? [] : [.peek]) + Peek.actions(of: item.peek) + takes(of: item, from: target.entry.spot.id) + (hasSettings(target.entry) ? [.settings] : [])
        }
        let aliases: [CommandAction] = runs.sheet(for: .alias) == nil || aliasRow(of: target) == nil ? [] : [.alias]
        if openSheetID(over: target) != nil, let item = target.item {
            let settings: [CommandAction] = hasSettings(target.entry) ? [.settings] : []
            let playback: [CommandAction] = if peekPane.isPeeking, case .video = peekPane.peek?.look { [.playback(isPlaying: !peekPane.isPaused)] } else { [] }
            return (peek(of: .item(item)) == nil ? [] : [.peek]) + playback + Peek.actions(of: item.peek) + takes(of: item, from: target.entry.spot.id) + settings + aliases
        }
        let hides: [CommandAction] = target.home != .panel || searchRow(of: selectedEntry) == nil ? [] : [.hide]
        guard openSheetID(over: target) == nil, target.item == nil else { return aliases + hides + (target.item.map { takes(of: $0, from: target.entry.spot.id) } ?? []) }
        let spot = target.entry.spot
        let opens: [CommandAction] = spot.keepsHistory ? [.open] : []
        let bound = boundHistory(of: spot).flatMap { entry($0) }
        let history: [CommandAction] = bound.map { [.history(titled: $0.spot.name)] } ?? (runsByID[Self.timelineSpot] != nil && spot.id != Self.timelineSpot ? [.history] : [])
        let commands = spot.pressableCommands.filter { $0.id != spot.mainCommand }.map(CommandAction.command)
        return opens + history + commands + aliases + hides
    }

    private func takes(of item: SpotItem, from id: String) -> [CommandAction] {
        Thing(row: item).map { takes(of: $0, from: id) } ?? []
    }

    private func takes(of value: Thing, from id: String) -> [CommandAction] {
        searchPane.index(cards)
        return searchPane.commands.takingActions(of: value, order: actionOrder(of: value)).filter { $0.spot != id }.map { CommandAction.take($0.action, by: $0.spot) }
    }

    func holdOption(_ isHeld: Bool) {
        guard var menu, menu.holdsOption != isHeld else { return }
        menu.holdsOption = isHeld
        self.menu = menu
    }

    func putFirst() {
        guard let menu, menu.putsFirst, let id = ActionOrder.id(of: menu.selectedRow?.action), let value = menuTarget?.thing else { return }
        try? write(.rest) { $0.order(actions: ActionOrder.first(id, in: actionOrder(of: value)), for: value.type) }
    }

    func actionOrder(of value: Thing) -> [String] {
        actionOrder(of: value.type)
    }

    func offered(on target: Target, answers: inout HookAnswers, asks: Bool) -> [OfferedAction] {
        guard target.item == nil, !target.isSeveral, let origin = origin(of: target.entry.spot) else { return [] }
        let word = OfferedAction.originWords.first { $0.value == origin }?.key ?? ""
        let isOpen = openSheetID(over: target) != nil
        var shown: [OfferedAction] = []
        let deadline = DispatchTime.now() + runs.frameWait
        for spot in runsByID.values.lazy.map(\.spot).filter({ !$0.offeredActions.isEmpty && !$0.isMenuHidden }).sorted(by: { $0.id < $1.id }) {
            var hidden: [String] = []
            for offer in spot.offeredActions {
                let id = offer.action.id
                let shows = offer.fits(origin) && (!isOpen || offer.conditions.contains(.overSheet)) && offer.conditions.allSatisfy { meets($0, target.entry) } && !hidden.contains { id.hasPrefix($0 + ".") }
                    && (offer.when == nil || answer(of: offer, by: spot, on: target, origin: word, until: deadline, answers: &answers, asks: asks)?.isEmpty == false)
                if shows { shown.append(offer) } else { hidden.append(id) }
            }
        }
        return shown
    }

    private func meets(_ condition: CardCondition, _ entry: Entry) -> Bool {
        switch condition {
        case .offPanel: isOffPanel(entry)
        case .onPanel: isOnPanel(entry)
        case .offDesktop: entry.spot.offers(.desktop) && !runs.desktop.contains(entry.id)
        case .onDesktop: runs.desktop.contains(entry.id)
        case .desktopFront: runs.desktop.contains(entry.id) && arrangement.desktop(of: entry.id).isInFront
        case .desktopBack: runs.desktop.contains(entry.id) && !arrangement.desktop(of: entry.id).isInFront
        case .offFloat: entry.spot.floats && !runs.floating.contains(entry.id)
        case .overSheet: true
        case .running: runs.hasJob(entry.id)
        }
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
        if let asking = session.menu.asking { menu.ask(asking) }
        menu.search(session.menu.query)
        menu.holdsOption = session.menu.holdsOption
        if menu.asking == nil, let action = session.menu.selectedRow?.action { menu.select(action) }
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
        afterUndo(of: action, on: target) { [weak self] in self?.start(action, offeredBy: owner, on: target) }
    }

    func start(_ action: CommandAction, offeredBy owner: String, on target: Target) {
        let press = Press(action)
        if press.closes { closeMenu() }
        close(on: press, shutsHub: true) {
            runsByID[owner]?.run(action, item: SpotItem(title: target.entry.state.title, run: target.entry.id), as: press) { [weak self] in
                guard let self, flow.current == nil || transition.id != nil else { return }
                closeMenu()
            }
        }
    }

    public func leaveMenu() {
        asOnePress {
            let leaves = isChipMenu && attachments.stack.isOn
            closeMenu()
            if leaves { leaveAttachment() }
        }
    }

    public func closeMenu(keepsFoot: Bool = false) {
        asOnePress {
            guard menu != nil else { return }
            if menuSession?.submenuRow != nil {
                menuSession?.submenuRow = nil
                host.hideSubmenu()
            }
            if menuSession?.target.home == .float { return menuSession = nil }
            let home = menuHome
            change(.grow(isOpen: false), {
                menuSession?.closingHome = home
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

    func pressMenu() {
        let isRunning = menu?.selectedRow.map { act(of: $0) != nil } ?? false
        if !isRunning, menu?.asksForNumber() == true { return }
        guard let row = menu?.press(), let target = menuTarget else { return }
        if let action = row.action, let owner = row.owner {
            return isRunning ? start(action, offeredBy: owner, on: target) : run(action, offeredBy: owner, on: target)
        }
        if let own = row.action?.ownID ?? (row.action == nil && target.item == nil ? target.entry.spot.mainCommand : nil), isLocked(own, of: target.entry.spot.id) {
            closeMenu()
            return grant(target.entry, for: own)
        }
        if let action = row.action, case .take = action.kind, action.after == .stay, target.chip != nil {
            cutMenu()
        } else {
            closeMenu()
        }
        if let action = row.action {
            isRunning ? start(action, on: target) : run(action, on: target)
        } else if let item = target.item {
            pick(item, of: target.entry, in: target.home)
        } else {
            run(target.entry)
        }
    }
}
