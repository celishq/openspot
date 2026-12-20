import Foundation

extension SpotsModel {
    private static let cardKeys = [ActionKey(name: "return"), ActionKey(name: "backspace")]

    func pressCardButton(with key: ActionKey) -> Bool {
        guard let run = selectedCardRun, let button = cardButtons(of: run).first(where: { $0.key == key }) else { return false }
        guard !key.isRepeat else { return true }
        setCardPart(run.spot.id, button.id, to: nil)
        return true
    }

    func withCardKeys(_ hint: String) -> String {
        guard let run = selectedCardRun else { return hint }
        let buttons = cardButtons(of: run)
        guard !buttons.isEmpty else { return hint }
        let labels = Set(buttons.compactMap { $0.key?.label })
        let rest = hint.components(separatedBy: "   ").filter { group in !labels.contains(String(group.prefix { $0 != " " })) }
        return (buttons.compactMap { button in button.key.map { "\($0.label) \(button.label)" } } + rest).filter { !$0.isEmpty }.joined(separator: "   ")
    }

    private func cardButtons(of run: SpotRun) -> [SpotPart] {
        let face = run.state.face
        guard let size = placements.first(where: { $0.index == selection.card })?.size, face.draws(on: size) else { return [] }
        let parts = face.shown(in: Style.Variant.card(size), page: run.stackPage).compactMap { id in face.node(id).flatMap { $0.kind == .button ? $0.part : nil } }
        return Self.cardKeys.compactMap { key in parts.first { $0.key == key } }
    }
}
