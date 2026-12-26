import Foundation

extension SpotRun {
    static let moveKey = "move"
    static let movePause: Duration = .milliseconds(300)

    func moveLine(by step: Int, toEdge: Bool = false, isRepeat: Bool = false) {
        guard toEdge, list.isMovable else { return list.moveOrScroll(by: step, toEdge: toEdge, isRepeat: isRepeat) }
        guard let item = selectedItem, let drag = list.drag(of: item.run) else { return list.moveLine(by: step) }
        if let move = drag.stepped(by: step)?.move { self.move(move) }
    }

    func move(_ move: RowMove) {
        guard list.isMovable else { return }
        list.apply(move)
        shownAnswer?.mark = nil
        let sent = running(Self.moveKey) == nil ? 0 : 1
        if moves.count > sent, moves.last?.item == move.item { moves.removeLast() }
        moves.append(move)
        after(Self.movePause, key: Self.moveKey) { [weak self] in self?.sendMove() }
    }

    func sendMovesNow() {
        guard let pause = pauses.removeValue(forKey: Self.moveKey) else { return }
        pause.cancel()
        sendMove()
    }

    private func sendMove() {
        guard running(Self.moveKey) == nil, let move = moves.first else { return }
        guard let action = list.reorderAction else {
            moves = []
            return
        }
        let isSent = act(Message(action, inputs: move.inputs), key: Self.moveKey, as: Act(ended: { [weak self] _ in
            guard let self, !moves.isEmpty else { return }
            moves.removeFirst()
            if pauses[Self.moveKey] == nil { sendMove() }
        }))
        if !isSent { moves = [] }
    }
}
