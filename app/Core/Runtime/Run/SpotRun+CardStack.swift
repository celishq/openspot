import Foundation

extension SpotRun {
    public var stackPage: Int {
        state.face.stack?.index(of: turnedPage) ?? 0
    }

    var stackPageMove: FlowMove? {
        state.face.stack?.shown(at: stackPage).flatMap { state.face.node($0.page) }.flatMap { FlowMove(BlockAct(block: $0.block)) }
    }

    @discardableResult
    func turnPage(by steps: Int) -> Bool {
        guard steps != 0, let shown = state.face.stack?.shown(at: stackPage + steps) else { return false }
        turnedPage = shown
        return true
    }

    func turnPage(to index: Int) {
        guard let shown = state.face.stack?.shown(at: index), index != stackPage else { return }
        turnedPage = shown
    }

    var stackPageInputs: [TextBlock.Field] {
        guard let shown = state.face.stack?.shown(at: stackPage) else { return [] }
        return [.init(key: Self.itemInput, value: shown.page)]
    }
}
