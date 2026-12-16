import Foundation

extension SpotsModel {
    private static let alertIndex = -1

    public var showsAlerts: Bool {
        alertRoom > 0
    }

    public var isOnAlerts: Bool {
        showsAlerts && selection == .alerts
    }

    public var panelOverflows: Bool {
        showsAlerts && !isArranging && panelTop + SpotPlacement.height(of: placements) + SpotTokens.hintBlock + SpotTokens.halo > SpotTokens.windowHeight
    }

    public var alertPlace: SpotPlacement {
        let size = AlertFace.size(columns: panel.columns)
        let drop = CGFloat(size.rows) * (SpotTokens.cell + SpotTokens.rowGap) - alertRoom
        return SpotPlacement(index: Self.alertIndex, row: -size.rows, column: 0, size: size, drop: drop, height: max(alertRoom - SpotTokens.rowGap, 0))
    }

    public func pressAlert(_ id: PanelAlert.ID, button: String) {
        asOnePress {
            guard alerts.takesPress(on: id), let alert = alerts.shown else { return }
            guard !alert.isQuestion else { return openAlert() }
            alerts.end(id, .answered(alert.answer(pressing: button, values: [:])))
        }
    }

    public func closeAlert(_ id: PanelAlert.ID) {
        asOnePress {
            guard alerts.takesPress(on: id) else { return }
            alerts.end(id, .closed)
        }
    }

    public func openAlert() {
        asOnePress {
            guard openSheetID == nil, let sheet = alerts.openSheet() else { return }
            Task {
                await reload()
                guard alerts.sheet === sheet else { return }
                guard isShown, openSheetID == nil, alerts.asks(sheet.alert) else { return alerts.closeSheet() }
                pushFirst(AlertSheet.id, moving: true)
            }
        }
    }

    public func showAlert(_ id: PanelAlert.ID) {
        asOnePress { alerts.show(id) }
    }

    @discardableResult
    public func stepAlert(by steps: Int) -> Bool {
        asOnePress {
            guard isOnAlerts, openSheetID == nil else { return false }
            alerts.step(by: steps)
            return true
        }
    }

    func pressAlert(with key: ActionKey) -> Bool {
        guard isOnAlerts, openSheetID == nil, !attachments.isOn, let alert = alerts.shown else { return false }
        guard !key.isRepeat else { return true }
        if !alert.waits, key == ActionKey(name: "backspace") {
            closeAlert(alert.id)
            return true
        }
        guard let button = alert.buttons.first(where: { $0.key == key }) else { return false }
        pressAlert(alert.id, button: button.id)
        return true
    }

    var alertHint: String {
        let keys = alerts.shown.map { $0.face.isOwn ? $0.buttons.reversed() : [] } ?? []
        let rows = [alerts.stack.alerts.count > 1 ? "←→ Next alert" : nil] + keys.map { button in button.key.map { "\($0.label) \(button.title)" } } + [alerts.shown?.waits == false ? "⌫ Dismiss" : nil, KeyRow.hint(of: [escapeRow])]
        return rows.compactMap { $0 }.joined(separator: "   ")
    }

    var hintDue: Date? {
        guard isOnAlerts, openSheetID == nil, let alert = alerts.shown, alert.waits else { return nil }
        return alert.due
    }

    func answersAlert(_ act: PanelAct) -> Bool {
        switch act {
        case .key(let key): openSheetID == AlertSheet.id || isOnAlerts && ["return", "backspace"].contains(key.name)
        case .press: openSheetID == AlertSheet.id
        default: false
        }
    }

    func moveFromAlerts(dx: Int, dy: Int) {
        if dx != 0 {
            stepAlert(by: dx)
        } else if dy > 0, let card = panel.first(in: placements) {
            selection = .card(card)
        }
    }

    func takeAlertRoom() {
        let room = content.isFixed && !isHubOpen ? alerts.stack.room(columns: panel.columns) : 0
        guard room != alertRoom else { return }
        if alertRoom == 0 { alerts.see() }
        alertRoom = room
        takePlacements()
        if room == 0, selection == .alerts { selection = firstCard }
    }
}

extension SpotsModel: AlertSurface {
    func turnAlerts(_ turn: () -> Void) {
        asOnePress {
            change(isShown ? .move : nil) {
                turn()
                takeAlertRoom()
            }
        }
    }

    func alertEnded(_ id: PanelAlert.ID) {
        if alerts.sheet?.alert.id == id, openSheetID == AlertSheet.id { closeSheet(moving: isShown) } else { alerts.dropEnded() }
    }
}
