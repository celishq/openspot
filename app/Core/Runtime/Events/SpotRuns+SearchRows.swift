extension SpotRuns {
    public func showSearchRows() {
        searchRowsChange += 1
        for run in byID.values where run.spot.lendsSearchRows {
            guard isPanelOpen || run.isInView || run.shownAnswer == nil || run.shownAnswer?.input?.stamp != stamps[run.spot.id] else { continue }
            run.showToEnd()
        }
    }

    func showStaleSearchRows() {
        guard !staleSearchRows.isEmpty else { return }
        Task { [weak self] in
            guard let self, isPanelOpen else { return }
            staleSearchRows.forEach { $0.showToEnd() }
        }
    }

    var staleSearchRows: [SpotRun] {
        byID.values.filter(hasStaleSearchRows)
    }

    func hasStaleSearchRows(_ run: SpotRun) -> Bool {
        run.spot.lendsSearchRows && run.shownAnswer?.input != searchRowsInput(of: run.spot.id)
    }

    func searchRowsInput(of id: String) -> SearchRowsInput {
        SearchRowsInput(change: searchRowsChange, stamp: stamps[id])
    }
}
