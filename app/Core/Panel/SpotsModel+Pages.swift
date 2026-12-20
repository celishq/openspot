import Foundation

extension SpotsModel {
    private static let cardKeys = [ActionKey(name: "return"), ActionKey(name: "backspace")]

    public func showPage(_ index: Int, of spot: String) {
        asOnePress { runsByID[spot]?.showCardPage(index) }
    }

    @discardableResult
    public func stepPage(by steps: Int) -> Bool {
        asOnePress {
            guard let run = selectedCardRun else { return false }
            return run.turnCardPage(by: steps)
        }
    }

    public var turnsPages: Bool {
        (selectedCardRun?.state.face.stack?.pages.count ?? 0) > 1
    }

    var hintLead: [String] {
        guard menu == nil, recording == nil, !isHubOpen, let run = selectedCardRun, run.state.face.places.contains(.hint) else { return [] }
        return run.state.face.words(in: .hint, page: run.cardPage)
    }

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

    private var selectedCardRun: SpotRun? {
        guard openSheetID == nil, !isArranging, !attachments.isOn, let entry = selectedEntry, entry.item == nil else { return nil }
        return runsByID[entry.id]
    }

    private func cardButtons(of run: SpotRun) -> [SpotPart] {
        let face = run.state.face
        guard let size = placements.first(where: { $0.index == selection.card })?.size, face.draws(on: size) else { return [] }
        let parts = face.shown(in: Style.Variant.card(size), page: run.cardPage).compactMap { id in face.node(id).flatMap { $0.kind == .button ? $0.part : nil } }
        return Self.cardKeys.compactMap { key in parts.first { $0.key == key } }
    }
}
