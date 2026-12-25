import Foundation

extension SpotsModel {
    public func press(_ part: SpotPart, of id: String, in place: ViewPlace) {
        asOnePress {
            guard let run = runsByID[id], let panel = run.panel else { return }
            if !part.isPressable, let item = panel.picks[part.id] {
                if case .float = place { return card(id: id).map { pick(item, of: $0, in: .float) } ?? () }
                return openEntry.map { pick(item, of: $0) } ?? ()
            }
            press(Press(part), confirm: part.isPressable ? panel.tree.confirm(of: part.id) : nil, of: id, in: place) { [weak run] press in
                if let run, run.panel != nil { run.press(part, as: press) }
            }
        }
    }

    public func pressCardPart(_ id: String, _ part: String, in place: ViewPlace = .card) {
        asOnePress {
            use(id)
            guard let run = runsByID[id] else { return }
            let face = run.state.face
            press(face.node(part)?.part.map(Press.init) ?? .stays, confirm: face.confirm(of: part), of: id, in: place, run.cardPress(of: part))
        }
    }

    public func set(_ part: SpotPart, of id: String, to value: String, in place: ViewPlace) {
        leave(place, on: part.closesOnSet ? Press(part) : .stays) { _ in runsByID[id]?.set(part, to: value) }
    }

    public func setCardPart(_ id: String, _ part: String, to value: String, in place: ViewPlace = .card) {
        use(id)
        guard let run = runsByID[id] else { return }
        let press = run.state.face.node(part)?.part.flatMap { $0.closesOnSet ? Press($0) : nil } ?? .stays
        leave(place, on: press) { _ in run.setCardPart(part, to: value) }
    }

    private func press(_ press: Press, confirm words: String?, of id: String, in place: ViewPlace, _ send: @escaping @MainActor (Press) -> Void) {
        guard let words else { return leave(place, on: press, send) }
        wait(words, of: id) { [weak self] in self?.leave(place, on: press, send) }
    }

    private func leave(_ place: ViewPlace, on press: Press, _ send: (Press) -> Void) {
        switch place {
        case .sheet(let id):
            if openSheetID == id { close(on: press) { send(press) } } else { send(press) }
        case .card:
            if openSheetID == nil { close(on: press) { send(press) } } else { send(press) }
        case .float(let id):
            send(.stays)
            if press.closes, runs.floating.contains(id) { land(id) }
        case .desktop, .sample, .preview:
            send(.stays)
        }
    }
}
