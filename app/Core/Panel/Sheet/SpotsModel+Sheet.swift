import Foundation

extension SpotsModel {
    public func failure(of entry: Entry) -> String? {
        failure(of: entry.item?.run, in: entry.spot.id)
    }

    public func refusals(of item: String?, in spot: String) -> Int {
        shakes[Self.shakeKey(of: item, in: spot)] ?? 0
    }

    static func shakeKey(of item: String?, in spot: String) -> String {
        "\(spot)\n\(item ?? "")"
    }

    public func failure(of item: String?, in spot: String) -> String? {
        guard let run = runsByID[spot], run.failedItem == item else { return nil }
        return run.failure
    }

    public var selectedEntry: Entry? {
        let list = visible
        guard let index = selection.card, list.indices.contains(index) else { return nil }
        return list[index]
    }

    public var showsSearch: Bool {
        if let form { return form.draft.choices != nil && !isArranging }
        return !isArranging && openSheet?.takesKeys != false
    }

    public var fieldTop: SheetTop {
        transition.id.flatMap { runsByID[$0]?.top } ?? .plain
    }

    public var openTop: SheetTop {
        openSheet?.top ?? .plain
    }

    public var openParts: SheetParts? {
        shownParts(of: openSheetID)
    }

    public func shownParts(of id: String?) -> SheetParts? {
        guard let id, form?.entry.id != id, let panel = runsByID[id]?.panel, panel.holdsParts else { return nil }
        return panel
    }

    public var openSheet: SpotRun? {
        openSheetID.flatMap { runsByID[$0] }
    }

    public var openEntry: Entry? {
        sheetEntry(openSheetID)
    }

    public func sheetEntry(_ id: String?) -> Entry? {
        guard let id else { return nil }
        if let held = leavingSheet(id) { return held.entry }
        if let entry = entry(id) { return entry }
        guard OwnedSheet.owner(of: id) != nil, let run = runsByID[id] else { return nil }
        return Entry(spot: run.spot, run: run)
    }

    public var openItems: ItemList? {
        openSheet?.list
    }

    public func stepBack() -> Bool {
        asOnePress {
            if !searchText.isEmpty {
                search("")
            } else if popPage() {
            } else if openSheetID != nil {
                closeSheet(moving: isShown)
            } else {
                return false
            }
            return true
        }
    }

    func presentSheet(of id: String, showingPanel: () -> Void = {}, landed: @escaping @MainActor (Bool) -> Void = { _ in }) {
        afterShowing(showingPanel) { [weak self] in
            guard let self else { return }
            pushFirst(id, moving: isShown, landed: landed)
        }
    }

    func afterShowing(_ showingPanel: () -> Void, _ open: @escaping @MainActor () -> Void) {
        let wasShown = isShown
        showingPanel()
        if wasShown { open() } else { host.nextFrame(open) }
    }

    @discardableResult
    public func openSettings(at place: SettingsPlace? = nil) -> Bool {
        if case .page(.spotOf(let id)) = place, let entry = cards.first(where: { $0.id == id && $0.item == nil }), !hasSettings(entry) {
            toast(.failure("\(entry.state.title) has nothing to set."))
            return false
        }
        return asOnePress {
            let wasOpen = settingsBook.isOpen
            arrange(at: hubTab(of: place ?? .general))
            settingsBook.open(at: place ?? .general, reads: wasOpen)
            showSettings(at: place ?? .general)
            return true
        }
    }

    public func pushFirst(_ id: String, moving: Bool, title: String? = nil, source: String? = nil, query: String? = nil, isDryRun: Bool = false, landed: @escaping @MainActor (Bool) -> Void = { _ in }) {
        if let spot = runsByID[id]?.spot, spot.fault != nil, let sheet = runs.editSheet(of: spot, isOwn: true) {
            return pushFirst(sheet.spot.id, moving: moving, title: title, source: source, query: query, landed: landed)
        }
        if !isDryRun, let spot = runsByID[id]?.spot, spot.opensToKeys {
            openSettings(at: .spotOf(id))
            return landed(true)
        }
        if openSheetID == nil { endFlow() }
        let page = FlowSheet(spot: id, title: title, source: source, query: query)
        flow.push(page.kept)
        runsByID[id]?.show(page)
        waitPush(moving: moving && openSheetID != nil && openSheetID != id && flow.index > 0)
        present(id, moving: moving, landed: landed)
    }

    func leavingSheet(_ id: String?) -> ClosingSheet? {
        guard transition.phase == .closing, let held = closingSheet, held.id == id else { return nil }
        return held
    }

    func present(_ id: String, moving: Bool, landed: @escaping @MainActor (Bool) -> Void = { _ in }) {
        if let shown = openSheetID, shown != id { stopRecording() }
        runsByID[id]?.open(waits: moving) { [weak self] in
            guard let self, !isHubOpen || id != runs.accessSheet else { return landed(false) }
            showSheet(id, moving: moving, landed: landed)
        }
    }

    public func closeSheet(moving: Bool) {
        asOnePress {
            if openSheetID != nil, openSheetID == runs.accessSheet { endGrant() }
            let closing = moving ? openSheetID.flatMap { id in
                runsByID[id].map { ClosingSheet(id: id, page: SheetPage(run: $0, rect: $0.sheetRect, query: searchText), entry: sheetEntry(id)) }
            } : nil
            if closing != closingSheet { closingSheet = closing }
            pendingAsk = nil
            keys.status = nil
            askedAnswer = nil
            stopRecording()
            showSheet(nil, moving: moving) {
                runs.closeOpen()
                endFlow()
            }
        }
    }

    public func close(_ place: ViewPlace) {
        asOnePress {
            switch place {
            case .card, .sample, .preview: break
            case .sheet(let id): if openSheetID == id { closeSheet(moving: true) }
            case .detached(let id): if runs.floating.contains(id) { land(id) }
            }
        }
    }

    public func panelDidHide() {
        isPanelHidden = true
        isAttachmentOpen = false
        attachmentEnd.cancel()
        if !shakes.isEmpty { shakes = [:] }
        noteMiss()
        finishPick()
        for entry in entries where entry.spot.answersSearch { runsByID[entry.id]?.answer("") }
        runs.panelClosed(keepsAnswers: park.isParked)
        if isFirstLaunch, !isWarming { isFirstLaunch = false }
        endHostedSheets(atHide: true)
        if let heldLayout { lay(heldLayout) }
    }

    func showSheet(_ list: String?, moving: Bool, ending: () -> Void = {}, landed: @escaping @MainActor (Bool) -> Void = { _ in }) {
        asOnePress {
            guard list != openSheetID else {
                dropWaitingPush()
                landed(true)
                return ending()
            }
            if let list, openSheetID != nil, transition.isOpen {
                let swapped = takeWaitingPush { [weak self] in
                    self?.transition.show(list, moves: true)
                    self?.transition.settle(list)
                }
                guard !swapped else { return landed(true) }
                change(moving ? .grow(isOpen: true) : nil, {
                    transition.show(list, moves: true)
                }) { [weak self] in
                    self?.snap { self?.transition.settle(list) }
                    landed(true)
                }
                return
            }
            dropWaitingPush()
            guard moving, hasPlace(list ?? transition.id) else {
                cutSheet(to: list)
                landed(true)
                return ending()
            }
            guard let list else {
                animate(isOpen: false) {
                    transition.hide(moves: true)
                    holdFieldDrop()
                    ending()
                }
                return
            }
            closeMenu(keepsFoot: true)
            snap {
                transition.show(list, moves: true, page: flow.current)
                holdFieldDrop()
            }
            host.nextFrame { [weak self] in
                self?.animate(isOpen: true, landed: landed) { self?.transition.start() }
            }
        }
    }

    func cutSheet(to list: String?) {
        snap {
            if let list { transition.show(list, moves: false, page: flow.current) } else { transition.hide(moves: false) }
            incomingDrop.field = nil
            incomingDrop.showsField = false
        }
        if list == nil { endHostedSheets() }
    }

    func hasPlace(_ id: String?) -> Bool {
        guard let id else { return false }
        return id == fieldSheet || runsByID[id] != nil || SpotSheetCard.of(id, in: self) != nil
    }

    private func animate(isOpen: Bool, landed: @escaping @MainActor (Bool) -> Void = { _ in }, _ body: () -> Void) {
        var motion = 0
        change(.grow(isOpen: isOpen), {
            body()
            motion = transition.motion
        }) { [weak self] in
            guard let self else { return }
            let isInstall = transition.id != nil && transition.id == fieldSheet
            snap {
                self.transition.finish(motion)
                if isInstall, self.transition.phase == .open {
                    self.incomingDrop.field = nil
                    self.incomingDrop.showsField = false
                }
            }
            if isInstall, transition.phase == .closed { hideFieldDrop() }
            if transition.phase == .closed { endHostedSheets() }
            landed(transition.phase == .open)
        }
    }

    private func holdFieldDrop() {
        guard let drop = reviewDrop else { return }
        incomingDrop.field = drop
        incomingDrop.showsField = true
    }

    func followSpotDrop(from old: SpotDrop?) {
        guard spotDrop != old else { return }
        if let drop = spotDrop {
            change(.grow(isOpen: true)) {
                incomingDrop.field = drop
                incomingDrop.showsField = true
            }
        } else if !isReviewing {
            hideFieldDrop()
        }
    }

    private func hideFieldDrop() {
        change(.grow(isOpen: false), { incomingDrop.showsField = false }) { [weak self] in
            guard let self, !incomingDrop.showsField else { return }
            incomingDrop.field = nil
        }
    }

    func bringParts(of id: String, _ bring: () -> Void) {
        let grows = growingSheet == id
        if grows { growingSheet = nil }
        change(grows || transition.id == id && transition.isOpen ? PanelMotion.grow(isOpen: true) : nil, bring)
        if id == openSheetID { recordAskedField() }
    }

    public func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void = {}) {
        pressChange = pressDepth == 0 ? nil : motion == nil ? .cut : .move
        host.change(motion, body, completion: completion)
    }

    func snap(_ body: () -> Void) {
        pressChange = pressDepth == 0 ? nil : .cut
        host.snap(body)
    }

    public func moveItem(by step: Int, toEdge: Bool = false) {
        openSheet?.list.move(by: step, toEdge: toEdge)
    }

    public func moveItemLine(by lines: Int, toEdge: Bool = false, isRepeat: Bool = false) {
        openSheet?.list.moveOrScroll(by: lines, toEdge: toEdge, isRepeat: isRepeat)
    }

    public func scrolledRows(in id: String, toTop: Bool, toEnd: Bool) {
        guard let run = runsByID[id], !run.list.isScrolled(toTop: toTop, toEnd: toEnd) else { return }
        run.list.scrolled(toTop: toTop, toEnd: toEnd)
    }

    public func runSelectedItem() {
        guard let item = openItems?.selectedItem else {
            createFromSearch()
            return
        }
        runItem(item)
    }

    public var showsHotkeys: Bool {
        command == .held && mode == .sheet
    }

    func runNumbered(_ key: ActionKey) -> Bool? {
        guard key.isCommand, !key.isShift, !peekPane.isPeeking, let number = Int(key.name), let item = openItems?.item(numbered: number) else { return nil }
        runItem(item)
        return true
    }

    public var createAction: CommandAction? {
        guard let list = openItems, !list.query.isEmpty, list.shown.isEmpty, list.search == .local, let spot = openEntry?.spot else { return nil }
        let takesText = { (action: CommandAction) in (try? spot.action(action.callName))?.textInput != nil }
        return spot.newAction.flatMap { takesText($0) ? $0 : nil }
            ?? spot.frameActions.first { $0.scope == .spot && takesText($0) }
            ?? spot.commands.map(CommandAction.command).first(where: takesText)
    }

    public func createFromSearch() {
        asOnePress {
            guard let action = createAction, let entry = openEntry else { return }
            let query = openItems?.query ?? ""
            guard let typed = try? entry.spot.action(action.callName), let input = typed.textInput else { return }
            guard typed.lacksInput else { return call(action, of: entry, query) }
            show(.form(typed.itemForm(values: [input.name: query], title: action.title)), of: action, on: Target(entry: entry, item: nil), prefill: "")
        }
    }

    public func moreRows(in id: String) {
        runsByID[id]?.more()
    }

    public func runItem(_ item: SpotItem) {
        guard !menuOwnsPointer, item.isSelectable, let entry = openEntry else { return }
        pick(item, of: entry)
    }

    public func finishPick() {
        guard let pick = closingPick else { return }
        closingPick = nil
        remember(pick.item, of: pick.entry)
        closeSheet(moving: false)
    }

    private func remember(_ item: SpotItem, of entry: Entry) {
        guard entry.spot.keepsRecent, let run = runsByID[entry.id] else { return }
        run.list.remember(item)
        files.remember(run.list.recent, of: entry.id)
    }

    public func pick(_ item: SpotItem, of entry: Entry, action: CommandAction? = nil, in place: SheetPlace = .panel) {
        asOnePress {
            if action == nil, item.isNewRow, let new = entry.spot.newAction {
                return run(new, on: Target(entry: entry, item: nil), in: place)
            }
            if action == nil, case .session(let session)? = item.move {
                Task { await openSession(session) }
                return
            }
            if action == nil, case .query(let text)? = item.move {
                openSheet?.search(text)
                return
            }
            if action == nil, case .push(let spot, let route, let title, let replace, let query)? = item.move, spot.map(opensSheet) ?? true {
                push(FlowSheet(spot: spot ?? entry.id, route: route, title: title ?? (route == nil ? nil : item.title), query: query), replace: replace)
                return
            }
            noteRun()
            if place.isDetached {
                if action == nil, item.records { return press(entry.id) }
                remember(item, of: entry)
                runsByID[entry.id]?.list.select(run: item.run)
            } else {
                if action == nil, item.records {
                    toggleRecording(id: item.run)
                    return
                }
                if action != nil || (entry.spot.pick == .close && item.after == .close && !entry.spot.takesHandlers) {
                    closingPick = (item, entry)
                    if isShown {
                        host.dismiss()
                    } else {
                        finishPick()
                    }
                }
            }
            let closes = !place.isDetached && entry.spot.takesHandlers && entry.spot.pick == .close && item.after == .close
            if let action {
                perform(action, on: Target(entry: entry, item: item))
            } else if entry.spot.takesHandlers, let run = runsByID[entry.id] {
                if closes { closingPick = (item, entry) }
                let wait = waitLine.start(item.wait, or: "Loading", on: item.run)
                run.pick(item, closes: closes) { [weak self] answer in
                    guard let self else { return }
                    waitLine.end(wait)
                    switch answer {
                    case .form, .stopped: if closingPick?.item == item { closingPick = nil }
                    default: break
                    }
                    guard case .form(let form) = answer else { return }
                    let press = CommandAction(id: ScriptEntry.press.name, title: item.title, wait: item.wait)
                    switch place {
                    case .float: showInPanel(form, of: press, on: Target(entry: entry, item: item))
                    case .panel: if isShown { show(.form(form), of: press, on: Target(entry: entry, item: item), prefill: "") }
                    }
                }
            } else {
                runsByID[entry.id]?.pick(item, closes: closes)
            }
        }
    }
}
