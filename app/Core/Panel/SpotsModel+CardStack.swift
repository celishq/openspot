import Foundation

extension SpotsModel {
    public func turnPage(to index: Int, of spot: String) {
        asOnePress { runsByID[spot]?.turnPage(to: index) }
    }

    @discardableResult
    public func turnPage(by steps: Int) -> Bool {
        asOnePress {
            guard let run = selectedCardRun else { return false }
            return run.turnPage(by: steps)
        }
    }

    public var hasPages: Bool {
        (selectedCardRun?.state.face.stack?.pages.count ?? 0) > 1
    }

    var selectedCardRun: SpotRun? {
        guard openSheetID == nil, !isArranging, !attachments.isOn, let entry = selectedEntry, entry.item == nil else { return nil }
        return runsByID[entry.id]
    }
}
