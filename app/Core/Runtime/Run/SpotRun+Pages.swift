import Foundation

extension SpotRun {
    struct PageState {
        let state: SpotState
        var rows: ItemList
        let panel: SheetParts?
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
            pageStates.append((route, PageState(state: state, rows: rows, panel: panel)))
        }
        if let show = running(Self.showKey) { stop(show) }
        showsAgain = false
        sheetAgain = false
        if let search = running(Self.searchKey) { stop(search) }
        page = next
        let kept = pageStates.first { $0.route == next.route }?.state
        forget(route: next.route)
        let blank = PageState(
            state: next.title.map { SpotState(title: $0, isOnPanel: spot.isOnPanel) } ?? spot.headerState,
            rows: ItemList(recent: rows.recent, search: rows.search, prompt: rows.prompt),
            panel: nil
        )
        if inPlace, kept == nil {
            heldPage = blank
        } else {
            heldPage = nil
            take(kept ?? blank, focusing: inPlace ? panel?.selected : nil)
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

    private func take(_ page: PageState, focusing part: String? = nil) {
        state = page.state
        list = page.rows
        var next = page.panel
        if let part { next?.focus(part) }
        panel = next
    }

    func dropHeldPage() {
        guard let blank = heldPage else { return }
        heldPage = nil
        take(blank)
    }

    var pageInputs: [TextBlock.Field] {
        showsSheet && heldPage == nil ? panel?.inputs ?? [] : []
    }

    func dropLink() {
        var next = rows
        if next.dropLink() { list = next }
        for index in pageStates.indices { pageStates[index].state.rows.dropLink() }
    }

    var cardState: SpotState {
        page.route == nil ? state : pageStates.first { $0.route == nil }?.state.state ?? state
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
