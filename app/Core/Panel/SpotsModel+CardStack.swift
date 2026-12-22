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

    func openStackPage(of entry: Entry) -> Bool {
        guard let run = selectedCardRun, run.spot.id == entry.id, let route = run.stackPageRoute, opensSheet(entry.id) else { return false }
        asOnePress {
            use(entry.id)
            let page = FlowSheet(spot: entry.id, route: route)
            endFlow()
            if hasPages { flow.push(FlowSheet(spot: entry.id)) }
            flow.push(page)
            show(page, moving: isShown)
        }
        return true
    }

    var selectedCardRun: SpotRun? {
        guard openSheetID == nil, !isArranging, !attachments.isOn, let entry = selectedEntry, entry.item == nil else { return nil }
        return runsByID[entry.id]
    }
}
