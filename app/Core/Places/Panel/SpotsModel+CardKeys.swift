import Foundation

extension SpotsModel {
    public static let cardKeys = [ActionKey(name: "return", isCommand: true), ActionKey(name: "backspace")] + (1...9).map { ActionKey(name: String($0), isCommand: true) }

    func pressCardButton(with key: ActionKey) -> Bool {
        guard let run = selectedCardRun, let button = cardButtons(of: run).first(where: { $0.part.key == key })?.part else { return false }
        guard !key.isRepeat else { return true }
        pressCardPart(run.spot.id, button.id)
        return true
    }

    public func showsKeys(ofCard id: String) -> Bool {
        selectedEntry?.id == id && selectedCardRun != nil
    }

    func withCardKeys(_ groups: [HintWords.Group]) -> [HintWords.Group] {
        let buttons = selectedCardRun.map(cardButtons(of:)) ?? []
        let named = buttons.filter { !$0.showsKey }.compactMap { button in button.part.key.map { HintWords.Group(key: $0.label, words: button.part.label) } }
        let keys = Set(buttons.compactMap { $0.part.key?.label })
        return named + groups.filter { !keys.contains($0.key ?? "") }
    }

    private func cardButtons(of run: SpotRun) -> [(part: SpotPart, showsKey: Bool)] {
        let face = run.state.face
        guard let size = placements.first(where: { $0.index == selection.card })?.size, face.draws(on: size) else { return [] }
        let variants = Style.Variant.card(size).union([.hint])
        let buttons = face.shown(in: variants, page: run.stackPage).compactMap { id -> (part: SpotPart, showsKey: Bool)? in
            guard let node = face.node(id), node.kind == .button, let part = node.part else { return nil }
            return (part, node.isFilled(in: variants))
        }
        return Self.cardKeys.compactMap { key in buttons.first { $0.part.key == key } }
    }
}
