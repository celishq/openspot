import Foundation

extension SpotsModel {
    public static let cardKeys = [ActionKey(name: "return"), ActionKey(name: "backspace")]

    func pressCardButton(with key: ActionKey) -> Bool {
        guard let run = selectedCardRun, let button = cardButtons(of: run).first(where: { $0.key == key }) else { return false }
        guard !key.isRepeat else { return true }
        pressCardPart(run.spot.id, button.id)
        return true
    }

    public func showsKeys(ofCard id: String) -> Bool {
        selectedEntry?.id == id && selectedCardRun != nil
    }

    func withCardKeys(_ groups: [HintWords.Group]) -> [HintWords.Group] {
        let buttons = selectedCardRun.map(cardButtons(of:))?.compactMap { button in button.key.map { HintWords.Group(key: $0.label, words: button.label) } } ?? []
        let keys = Set(buttons.compactMap(\.key))
        return buttons + groups.filter { !keys.contains($0.key ?? "") }
    }

    private func cardButtons(of run: SpotRun) -> [SpotPart] {
        let face = run.state.face
        guard let size = placements.first(where: { $0.index == selection.card })?.size, face.draws(on: size) else { return [] }
        let parts = face.shown(in: Style.Variant.card(size), page: run.stackPage).compactMap { id in face.node(id).flatMap { $0.kind == .button ? $0.part : nil } }
        return Self.cardKeys.compactMap { key in parts.first { $0.key == key } }
    }
}
