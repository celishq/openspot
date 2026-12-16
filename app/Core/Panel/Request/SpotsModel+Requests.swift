import Foundation

extension SpotsModel {
    static let requestCard = -1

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

    public func answer(_ id: PanelRequest.ID, pressing button: String) {
        asOnePress {
            guard requests.takesPress(on: id), let request = requests.shown else { return }
            requests.end(id, .answered(request.answer(pressing: button, values: [:])))
        }
    }

    public func closeRequest(_ id: PanelRequest.ID) {
        asOnePress {
            guard requests.takesPress(on: id) else { return }
            requests.end(id, .closed)
        }
    }

    public func openRequest() {
        asOnePress {
            guard let request = requests.shown, request.opens, requests.takesPress(on: request.id), openSheetID == nil, requestSheet == nil else { return }
            let sheet = RequestSheet(request) { [requests] id, answer in await requests.end(id, .answered(answer)) }
            requestSheet = sheet
            Task {
                await reload()
                guard requestSheet === sheet else { return }
                guard isShown, openSheetID == nil, requests.isWaiting(request.id) else { return requestSheet = nil }
                pushFirst(RequestSheet.id, moving: true)
            }
        }
    }

    public func showRequest(_ id: PanelRequest.ID) {
        asOnePress { requests.show(id) }
    }

    @discardableResult
    public func stepRequest(by steps: Int) -> Bool {
        asOnePress {
            guard isOnRequests, openSheetID == nil else { return false }
            requests.step(by: steps)
            return true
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
        guard let button = request.buttons.first(where: { $0.key == key }) else { return false }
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

    func moveFromRequests(dx: Int, dy: Int) {
        if dx != 0 {
            stepRequest(by: dx)
        } else if dy > 0, let card = panel.first(in: placements) {
            selected = card
        }
    }

    func takeRequestRoom() {
        let room = requests.shown != nil && content.isFixed && !isHubOpen ? RequestStack.room : 0
        guard room != requestRoom else { return }
        requestRoom = room
        if room > 0 { requests.see() }
        takePlacements()
        if room == 0, selected == Self.requestCard { selected = firstCard }
    }
}

extension SpotsModel: RequestSurface {
    func turnRequests(_ turn: () -> Void) {
        asOnePress {
            change(isShown ? .move : nil) {
                turn()
                takeRequestRoom()
            }
        }
    }

    func requestEnded(_ id: PanelRequest.ID) {
        if requestSheet?.request.id == id, openSheetID == RequestSheet.id { closeSheet(moving: isShown) } else { requests.dropEnded() }
    }
}
