import Foundation

extension SpotsModel {
    private static let noteIndex = -1

    public var showsNotes: Bool {
        noteRoom > 0
    }

    public var isOnNotes: Bool {
        selection == .notes && showsNotes
    }

    public var panelOverflows: Bool {
        showsNotes && !isArranging && panelTop + SpotPlacement.height(of: placements) + SpotTokens.hintBlock + SpotTokens.halo > SpotTokens.windowHeight
    }

    public var notePlace: SpotPlacement {
        SpotPlacement(index: Self.noteIndex, row: -NoteStack.rows, column: 0, size: SpotSize(columns: panel.columns, rows: NoteStack.rows))
    }

    public func answer(_ id: PanelNote.ID, pressing button: String) {
        asOnePress {
            guard notes.takesPress(on: id), let note = notes.shown else { return }
            notes.end(id, .answered(note.answer(pressing: button, values: [:])))
        }
    }

    public func closeNote(_ id: PanelNote.ID) {
        asOnePress {
            guard notes.takesPress(on: id) else { return }
            notes.end(id, .closed)
        }
    }

    public func openNote() {
        asOnePress {
            guard let note = notes.shown, note.opens, notes.takesPress(on: note.id), openSheetID == nil, noteSheet == nil else { return }
            let sheet = NoteSheet(note) { [notes] id, answer in await notes.end(id, .answered(answer)) }
            noteSheet = sheet
            Task {
                await reload()
                guard noteSheet === sheet else { return }
                guard isShown, openSheetID == nil, notes.isLive(note.id) else { return noteSheet = nil }
                pushFirst(NoteSheet.id, moving: true)
            }
        }
    }

    public func showNote(_ id: PanelNote.ID) {
        asOnePress { notes.show(id) }
    }

    @discardableResult
    public func stepNote(by steps: Int) -> Bool {
        asOnePress {
            guard isOnNotes, openSheetID == nil else { return false }
            notes.step(by: steps)
            return true
        }
    }

    func pressNote(with key: ActionKey) -> Bool {
        guard isOnNotes, openSheetID == nil, !attachments.isOn, let note = notes.shown else { return false }
        guard !key.isRepeat else { return true }
        if note.isNews {
            guard key == ActionKey(name: "backspace") else { return false }
            closeNote(note.id)
            return true
        }
        if note.isQuestion {
            guard key == ActionKey(name: "return") else { return false }
            openNote()
            return true
        }
        guard let button = note.buttons.first(where: { $0.key == key }) else { return false }
        answer(note.id, pressing: button.id)
        return true
    }

    func answersNote(_ act: PanelAct) -> Bool {
        switch act {
        case .key(let key): openSheetID == NoteSheet.id || isOnNotes && ["return", "backspace"].contains(key.name)
        case .press: openSheetID == NoteSheet.id
        default: false
        }
    }

    func moveFromNotes(dx: Int, dy: Int) {
        if dx != 0 {
            stepNote(by: dx)
        } else if dy > 0, let card = panel.first(in: placements) {
            selected = card
        }
    }

    func takeNoteRoom() {
        let room = notes.shown != nil && content.isFixed && !isHubOpen ? NoteStack.room : 0
        guard room != noteRoom else { return }
        noteRoom = room
        if room > 0 { notes.see() }
        takePlacements()
        if room == 0, selection == .notes { selection = firstCard }
    }
}

extension SpotsModel: NoteSurface {
    func turnNotes(_ turn: () -> Void) {
        asOnePress {
            change(isShown ? .move : nil) {
                turn()
                takeNoteRoom()
            }
        }
    }

    func noteEnded(_ id: PanelNote.ID) {
        if noteSheet?.note.id == id, openSheetID == NoteSheet.id { closeSheet(moving: isShown) } else { notes.dropEnded() }
    }
}
