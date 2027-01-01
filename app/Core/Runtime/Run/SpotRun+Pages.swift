import Foundation

extension SpotRun {
    struct PageState {
        let state: SpotState?
        var rows: ItemList
        let panel: SheetParts?
        var text: String?
        var isCarried = false
    }

    struct ReadySheet {
        let sheet: CarriedSheet
        let rows: ItemList.Rows
    }

    @discardableResult
    public func show(_ next: FlowSheet, inPlace: Bool = false) -> Bool {
        let shown = page
        if next.title != shown.title || next.source != shown.source || next.query != shown.query { page = next }
        guard next.route != shown.route else {
            if let query = next.query { take(query: query) }
            if link.isAsking, next.query != shown.query { sheetAgain = true }
            return true
        }
        let route = shown.route
        if heldPage == nil {
            forget(route: route)
            pageStates.append((route, PageState(state: state, rows: rows, panel: panel, text: pageText)))
        }
        if let show = running(Self.showKey) { stop(show) }
        showsAgain = false
        sheetAgain = false
        if let search = running(Self.searchKey) { stop(search) }
        page = next
        let kept = pageState(of: next.route)
        forget(route: next.route)
        let blank = PageState(
            state: next.title.map { SpotState(title: $0, isOnPanel: spot.isOnPanel) } ?? spot.headerState,
            rows: ItemList(recent: rows.recent, search: rows.search, prompt: rows.prompt),
            panel: nil
        )
        if inPlace, kept == nil {
            heldPage = blank
            pageText = nil
        } else {
            heldPage = nil
            take(kept ?? blank, titled: blank.state, focusing: inPlace ? panel?.selected : nil)
        }
        if let query = next.query { take(query: query) }
        dropAnswer()
        if showsSheet {
            show(need: .change, event: .sheet)
        } else if next.route == nil, runs.isPanelOpen {
            show(need: .change, event: .panel)
        }
        return kept != nil
    }

    private func take(_ page: PageState, titled blank: SpotState? = nil, focusing part: String? = nil) {
        if let next = page.state ?? blank { state = next }
        list = page.rows
        pageText = page.text
        var next = page.panel
        next?.show(in: runs.variants(of: spot.id))
        if let part { next?.focus(part) }
        panel = next
    }

    func page(from frame: String, to purpose: Purpose) async -> String {
        guard spot.triggers.sendsParts, case .ask(.show) = purpose else { return frame }
        let route = route
        let next = await PageInParts.reading(frame, over: pageText)
        if next.isWhole, self.route == route { pageText = frame }
        return next.text
    }

    func ready(_ sheets: [CarriedSheet]) async -> [ReadySheet] {
        let bases = sheets.map { sheet in (sheet: sheet, rows: rows(of: sheet.route), search: Self.search(of: sheet.frame, in: spot)) }
        guard !bases.isEmpty else { return [] }
        return await Task.detached(priority: .userInitiated) {
            bases.map { ReadySheet(sheet: $0.sheet, rows: $0.rows.ready($0.sheet.frame.items, search: $0.search)) }
        }.value
    }

    func carry(_ sheets: [ReadySheet]) {
        for ready in sheets where ready.sheet.route != route {
            let frame = ready.sheet.frame
            var rows = rows(of: ready.sheet.route)
            rows.take(shape(of: frame))
            rows.take(prompt: frame.searchPrompt)
            rows.take(new: spot.newAction, takesText: spot.makingAction != nil)
            rows.replace(ready.rows)
            var panel = SheetParts(output: frame, variants: runs.variants(of: spot.id))
            if let part = pageState(of: ready.sheet.route)?.panel?.selected { panel.focus(part) }
            forget(route: ready.sheet.route)
            pageStates.append((ready.sheet.route, PageState(state: spot.showsState ? try? spot.state(of: frame) : nil, rows: rows, panel: panel, isCarried: true)))
        }
        let excess = pageStates.count(where: \.state.isCarried) - CarriedSheet.limit
        pageStates.filter(\.state.isCarried).prefix(max(excess, 0)).forEach { forget(route: $0.route) }
    }

    func dropCarried() {
        pageStates.removeAll(where: \.state.isCarried)
    }

    private func rows(of route: String) -> ItemList {
        pageState(of: route)?.rows ?? ItemList(recent: rows.recent, search: rows.search, prompt: rows.prompt)
    }

    private func pageState(of route: String?) -> PageState? {
        pageStates.first { $0.route == route }?.state
    }

    func dropHeldPage() {
        guard let blank = heldPage else { return }
        heldPage = nil
        take(blank)
    }

    var pageInputs: [TextBlock.Field] {
        guard showsSheet, heldPage == nil else { return [] }
        return (panel?.inputs ?? []) + (list.sorting.asked.map { [.init(key: ListSort.input, value: $0.text)] } ?? [])
    }

    func dropLink() {
        var next = rows
        if next.dropLink() { list = next }
        for index in pageStates.indices { pageStates[index].state.rows.dropLink() }
    }

    var cardState: SpotState {
        page.route == nil ? state : pageState(of: nil)?.state ?? state
    }

    func cardShape(besides lines: Frame) -> CardShape? {
        route == nil || lines.isBlank ? nil : spot.shape
    }

    private static let routeInput = "openspot.route"
    static let queryInput = "openspot.query"
    private static let forInput = "openspot.for"

    func holdPageMotion(start: @escaping () -> Void) {
        guard !hasAnswer else { return start() }
        runs.opening.holdMotion(of: spot.id, limited: true, start: start)
    }

    func forget(route: String?) {
        pageStates.removeAll { $0.route == route }
    }

    func message(of call: Call, values: FieldValues) -> Message {
        var message = call.message
        if let route { message.inputs.append(.init(key: Self.routeInput, value: route)) }
        if let asking = held?.asking { message.inputs.append(.init(key: Self.forInput, value: asking)) }
        if let subject { message.inputs += subject }
        message.settings = values.settings
        return message
    }

    var fieldValues: FieldValues {
        FieldValues(of: spot, in: runs.settings, secrets: runs.secrets?.values(of: spot.id) ?? [:])
    }
}
