import Foundation

extension SpotsModel {
    public static let cardKeys = [ActionKey(name: "return", isCommand: true), ActionKey(name: "backspace")]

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
        let variants = Style.Variant.card(size)
        let buttons = face.shown(in: variants, page: run.stackPage).compactMap { id -> (part: SpotPart, showsKey: Bool)? in
            guard let node = face.node(id), node.kind == .button, let part = node.part else { return nil }
            let showsKey = part.press == .line && SpotPart.Look.fillsCardRoom(SpotPart.Look(style: node.style.resolved(for: variants)), grows: node.style.grows == true)
            return (part, showsKey)
        }
        return Self.cardKeys.compactMap { key in buttons.first { $0.part.key == key } }
    }
}
