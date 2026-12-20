import Foundation

extension SpotRun {
    public var cardPage: Int {
        state.face.stack?.index(of: shownCardPage) ?? 0
    }

    @discardableResult
    func turnCardPage(by steps: Int) -> Bool {
        guard steps != 0, let shown = state.face.stack?.shown(at: cardPage + steps) else { return false }
        shownCardPage = shown
        return true
    }

    func showCardPage(_ index: Int) {
        guard let shown = state.face.stack?.shown(at: index), index != cardPage else { return }
        shownCardPage = shown
    }

    var cardPageInputs: [TextBlock.Field] {
        guard let shown = state.face.stack?.shown(at: cardPage) else { return [] }
        return [.init(key: Self.itemInput, value: shown.page)]
    }
}
