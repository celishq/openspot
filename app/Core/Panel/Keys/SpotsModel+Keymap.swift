import Foundation

extension SpotsModel {
    func takeMode() {
        let next: WindowMode = recording != nil ? .recording : isMenuOpen ? .menu : isArranging ? .arrange : form != nil ? .form : openSheetID != nil ? .sheet : .panel
        if next != mode { mode = next }
    }

    public func handleKey(_ key: ActionKey) -> Bool {
        spoilCommand(by: key)
        return take(key, in: keyRows(of: mode))
    }

    public func handleSearchKey(_ key: ActionKey) -> Bool {
        guard mode == .sheet || mode == .panel, showsSearch, openParts?.selectedPart == nil else { return false }
        return take(key, in: searchRows)
    }

    public func handlePanelKey(_ key: ActionKey, isPlain: Bool = true) -> Bool {
        asOnePress {
            if handleKey(key) { return true }
            guard key.name == "return" || key.name == "backspace" ? isPlain : Arrow(rawValue: key.name) != nil else { return false }
            return handleSearchKey(key)
        }
    }

    private func take(_ key: ActionKey, in rows: [KeyRow]) -> Bool {
        asOnePress {
            for row in rows where row.takes(key) {
                if let handled = row.act(key) { return handled }
            }
            return false
        }
    }

    public func pressHint(_ label: String) {
        asOnePress {
            guard let key = ActionKey(label: label) else { return }
            if !handleKey(key) { _ = handleSearchKey(key) }
        }
    }

    func keyRows(of mode: WindowMode) -> [KeyRow] {
        switch mode {
        case .recording: recordingRows
        case .menu: menuRows
        case .arrange: arrangeRows
        case .form: formRows
        case .sheet, .panel: spotRows
        }
    }

    var escapeWords: String {
        flow.behind == nil && openSheetID != AlertSheet.id ? "Close" : "Back"
    }

    var escapeRow: KeyRow {
        KeyRow("escape", words: escapeWords, does: { [self] _ in
            if let target, let action = target.entry.spot.frameActions(for: target.item).first(where: { $0.key == ActionKey(name: "escape") }) {
                run(action, on: target)
            } else if !stepBack() {
                endSession()
            }
        })
    }

    var closeRow: KeyRow {
        KeyRow("w", command: true, does: { [self] _ in endSession() })
    }

    var settingsRow: KeyRow {
        let shows = spot(openedBy: Self.settingsKey) == nil && target.map { (openSheetID != nil || $0.item == nil) && hasSettings($0.entry) } ?? false
        return KeyRow(",", command: true, words: shows ? "Settings" : nil) { [self] key in
            openSheet(on: key) ? true : nil
        }
    }


    private var spotRows: [KeyRow] {
        var rows: [KeyRow] = [
            .any { [self] key in handleStepKey(key) },
        ]
        let parts = openParts
        let partKey = KeyRow.any { [self] key in
            guard let part = parts?.parts.first(where: { $0.key == key }) else { return nil }
            pressPart(part)
            return true
        }
        if let parts, !parts.showsRows {
            let scroll = { [self] (step: Int) -> @MainActor (ActionKey) -> Bool? in
                { [self] _ in
                    guard parts.scrollsByArrows else { return nil }
                    openSheet?.scrollPanel(by: step)
                    return true
                }
            }
            return rows + [
                partKey,
                KeyRow("k", command: true) { [self] _ in
                    guard let target else { return nil }
                    openMenu(on: target)
                    return menu != nil
                },
                KeyRow("escape", does: { [self] _ in if !stepBack() { endSession() } }),
                closeRow,
                KeyRow("up", act: scroll(-1)),
                KeyRow("down", act: scroll(1)),
                .any { [self] key in
                    guard let part = parts.selectedPart else { return false }
                    return handleFocusKey(key, part)
                },
            ]
        }
        if let parts {
            rows.append(.any { [self] key in handleRowsPanelKey(key, parts) ? true : nil })
            rows.append(partKey)
        }
        rows += [
            KeyRow("tab", shift: nil) { [self] key in takeTab(back: key.isShift) },
            KeyRow("escape") { [self] _ in
                guard attachments.isOn, openSheetID == nil else { return nil }
                leaveAttachment()
                return true
            },
            peekEscapeRow,
            escapeRow,
            KeyRow("k", command: true) { [self] _ in
                guard let target else { return nil }
                openMenu(on: target)
                return menu != nil
            },
            .any { [self] key in target.flatMap { runAction(with: key, on: $0) } },
            .any { [self] key in runNumbered(key) },
            peekRow,
        ] + peekPageRows + [
            .any { [self] key in openSheet(on: key) ? true : nil },
            closeRow,
        ]
        return rows
    }

    private var searchRows: [KeyRow] {
        [
            KeyRow("return") { [self] key in pressAlert(with: key) ? true : nil },
            KeyRow("backspace") { [self] key in pressAlert(with: key) ? true : nil },
            KeyRow("return") { [self] key in pressCardButton(with: key) ? true : nil },
            KeyRow("backspace") { [self] key in pressCardButton(with: key) ? true : nil },
            KeyRow("return", shift: nil, does: { [self] _ in runSelected() }),
        ] + Arrow.allCases.map { [self] arrow in
            KeyRow(arrow.rawValue, command: nil, shift: nil) { key in
                arrow.isSide ? self.moveAlong(by: arrow.dx, toEdge: key.isCommand) : self.moveLine(by: arrow.dy, toEdge: key.isCommand, isRepeat: key.isRepeat)
            }
        }
    }

    private func runAction(with key: ActionKey, on target: Target) -> Bool? {
        let typesKey = !searchText.isEmpty && Self.editsText(key)
        var none = HookAnswers()
        if !typesKey, !target.entry.spot.frameActions(for: target.item).contains(where: { $0.key == key }),
           let offer = offered(on: target, answers: &none, asks: false).first(where: { $0.action.key == key }) {
            run(offer.action, offeredBy: offer.owner, on: target)
            return true
        }
        let quiet = typesKey ? [] : extras(on: target)
        guard let action = (target.entry.spot.frameActions(for: target.item) + quiet).first(where: { $0.key == key }) else { return nil }
        run(action, on: target)
        return true
    }

    private func moveLine(by step: Int, toEdge: Bool, isRepeat: Bool) -> Bool {
        if openSheetID == nil {
            moveSelection(dx: 0, dy: step, toEdge: toEdge)
        } else {
            moveItemLine(by: step, toEdge: toEdge, isRepeat: isRepeat)
        }
        return true
    }

    var sideArrowsEditText: Bool {
        !isArranging && !searchText.isEmpty
    }

    private func moveAlong(by step: Int, toEdge: Bool) -> Bool? {
        if openSheetID != nil {
            guard let before = openItems?.selected, (openItems?.perLine ?? 1) > 1 else { return false }
            moveItem(by: step, toEdge: toEdge)
            return openItems?.selected != before
        }
        guard !sideArrowsEditText else { return false }
        if selectedIsSlider, !toEdge {
            adjustSelected(by: Double(5 * step))
        } else {
            moveSelection(dx: step, dy: 0, toEdge: toEdge)
        }
        return true
    }
}
