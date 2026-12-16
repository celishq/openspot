import Foundation

extension SpotsModel {
    static let requestCard = -1
    static let requestPause: TimeInterval = 0.5
    private static let requestLeeway: Duration = .seconds(1)

    public var showsRequests: Bool {
        requestRoom > 0
    }

    public var isOnRequests: Bool {
        selected == Self.requestCard && showsRequests
    }

    public var panelOverflows: Bool {
        showsRequests && !isArranging && panelTop + SpotPlacement.height(of: placements) + SpotTokens.hintBlock + SpotTokens.halo > SpotTokens.windowHeight
    }

    public var requestPlace: SpotPlacement {
        SpotPlacement(index: Self.requestCard, row: -RequestStack.rows, column: 0, size: SpotSize(columns: panel.columns, rows: RequestStack.rows))
    }

    public func answer(to request: PanelRequest) async -> RequestEnd {
        let expiry = Task { [weak self, clock = runs.clock] in
            try await clock.sleep(until: request.due, leeway: Self.requestLeeway)
            self?.end(request.id, .expired)
        }
        defer { expiry.cancel() }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { waiting in
                guard !Task.isCancelled else { return waiting.resume(returning: .stopped) }
                var next = requests
                guard next.add(request) else { return waiting.resume(returning: .full) }
                requestWaits[request.id] = waiting
                take(next)
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.end(request.id, .stopped) }
        }
    }

    public func answer(_ id: PanelRequest.ID, pressing button: String) {
        asOnePress {
            guard takesPress(on: id), let request = requests.shown else { return }
            end(id, .answered(request.answer(pressing: button, values: [:])))
        }
    }

    func pressRequest(with key: ActionKey) -> Bool {
        guard isOnRequests, openSheetID == nil, !attachments.isOn, let request = requests.shown else { return false }
        guard !key.isRepeat else { return true }
        if request.isQuestion {
            guard key == ActionKey(name: "return") else { return false }
            openRequest()
            return true
        }
        guard let button = request.buttons.first(where: { request.key(of: $0.id) == key }) else { return false }
        answer(request.id, pressing: button.id)
        return true
    }

    func answersRequest(_ act: PanelAct) -> Bool {
        switch act {
        case .key(let key): openSheetID == RequestSheet.id || isOnRequests && ["return", "backspace"].contains(key.name)
        case .press: openSheetID == RequestSheet.id
        default: false
        }
    }

    func seeRequest() {
        requestShown = runs.clock.now()
    }

    public func closeRequest(_ id: PanelRequest.ID) {
        asOnePress {
            guard takesPress(on: id) else { return }
            end(id, .closed)
        }
    }

    public func openRequest() {
        asOnePress {
            guard let request = requests.shown, request.opens, takesPress(on: request.id), openSheetID == nil, requestSheet == nil else { return }
            let sheet = RequestSheet(request) { [weak self] id, answer in await self?.end(id, .answered(answer)) }
            requestSheet = sheet
            Task {
                await reload()
                guard requestSheet === sheet else { return }
                guard isShown, openSheetID == nil, requestWaits[request.id] != nil else { return requestSheet = nil }
                pushFirst(RequestSheet.id, moving: true)
            }
        }
    }

    public func showRequest(_ id: PanelRequest.ID) {
        asOnePress {
            var next = requests
            next.show(id)
            take(next)
        }
    }

    @discardableResult
    public func stepRequest(by steps: Int) -> Bool {
        asOnePress {
            guard isOnRequests, openSheetID == nil else { return false }
            var next = requests
            next.step(by: steps)
            take(next)
            return true
        }
    }

    func moveFromRequests(dx: Int, dy: Int) {
        if dx != 0 {
            stepRequest(by: dx)
        } else if dy > 0, let card = panel.first(in: placements) {
            selected = card
        }
    }

    private func takesPress(on id: PanelRequest.ID) -> Bool {
        requests.shown?.id == id && requestWaits[id] != nil && runs.clock.now().timeIntervalSince(requestShown) >= Self.requestPause
    }

    private func end(_ id: PanelRequest.ID, _ end: RequestEnd) {
        guard let waiting = requestWaits.removeValue(forKey: id) else { return }
        waiting.resume(returning: end)
        if requestSheet?.request.id == id, openSheetID == RequestSheet.id { closeSheet(moving: isShown) } else { dropEndedRequests() }
    }

    func dropEndedRequests() {
        var next = requests
        next.remove(Set(next.requests.map(\.id).filter { requestWaits[$0] == nil }))
        take(next)
    }

    private func take(_ next: RequestStack) {
        guard next != requests else { return }
        if next.shown?.id != requests.shown?.id { seeRequest() }
        asOnePress {
            change(isShown ? .move : nil) {
                requests = next
                takeRequestRoom()
            }
        }
    }

    func takeRequestRoom() {
        let room = requests.shown != nil && content.isFixed && !isHubOpen ? RequestStack.room : 0
        guard room != requestRoom else { return }
        requestRoom = room
        if room > 0 { seeRequest() }
        takePlacements()
        if room == 0, selected == Self.requestCard { selected = firstCard }
    }
}
