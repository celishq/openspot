import Foundation

extension SpotsModel {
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

    var selectedCardRun: SpotRun? {
        guard openSheetID == nil, !isArranging, !attachments.isOn, let entry = selectedEntry, entry.item == nil else { return nil }
        return runsByID[entry.id]
    }
}
