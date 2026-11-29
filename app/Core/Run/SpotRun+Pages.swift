import Foundation

extension SpotRun {
    struct PageState {
        let state: SpotState
        let rows: ItemList
        let panel: SheetParts?
    }

    @discardableResult
    public func show(_ next: FlowSheet) -> Bool {
        let shown = page
        if next.title != shown.title || next.source != shown.source { page = next }
        guard next.route != shown.route else {
            if let query = next.query { take(query: query) }
            return true
        }
        let route = shown.route
        forget(route: route)
        pageStates.append((route, PageState(state: state, rows: rows, panel: panel)))
        if let show = running(Self.showKey) { stop(show) }
        if let search = running(Self.searchKey) { stop(search) }
        page = next
        let kept = pageStates.first { $0.route == next.route }?.state
        forget(route: next.route)
        state = kept?.state ?? spot.headerState
        list = kept?.rows ?? ItemList(recent: rows.recent, search: rows.search, prompt: rows.prompt)
        panel = kept?.panel
        if let query = next.query { take(query: query) }
        answered = nil
        lastAnswer = nil
        shownFrame = nil
        if showsSheet { show(need: .change, event: .sheet) }
        return kept != nil
    }

    private static let routeInput = "route"
    private static let forInput = "for"
    private static let titleInput = "title"
    private static let appInput = "app"

    func holdPageMotion(start: @escaping () -> Void) {
        guard answered == nil else { return start() }
        runs.opening.holdMotion(of: spot.id, limited: true, start: start)
    }

    func forget(route: String?) {
        pageStates.removeAll { $0.route == route }
    }

    func message(of call: Call, values: FieldValues) -> Message {
        var message = call.message
        if let route { message.inputs.append(.init(key: Self.routeInput, value: route)) }
        if let heldFor { message.inputs.append(.init(key: Self.forInput, value: heldFor)) }
        if let subject {
            message.inputs += subject.texts.map { .init(key: subject.kind.rawValue, value: $0) }
            if let title = subject.title { message.inputs.append(.init(key: Self.titleInput, value: title)) }
            if let app = subject.app { message.inputs.append(.init(key: Self.appInput, value: app)) }
        }
        message.settings = values.settings
        return message
    }

    var fieldValues: FieldValues {
        FieldValues(of: spot, in: runs.settings, secrets: runs.secrets?.values(of: spot.id) ?? [:])
    }
}
