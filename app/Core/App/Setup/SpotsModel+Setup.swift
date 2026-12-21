import Foundation

extension SpotsModel {
    public func settleSetup() async {
        await Self.settle(SetupFolder(places: files))
    }

    @concurrent
    private nonisolated static func settle(_ setups: SetupFolder) async {
        try? setups.settle()
    }

    func prepareSwitch() -> [String: String] {
        toasts.settleAll()
        return runs.runningNames
    }

    func take(_ change: SetupChange, theme: Theme) async {
        if openSheetID.map({ change.stopped.contains($0) || change.changed.contains($0) }) == true { closeSheet(moving: isShown) }
        forgetArrangements()
        await reload()
        runs.restart(change.changed)
        rebuildEntries()
        take(theme)
        let waiting = change.stopped.reduce(0) { $0 + runs.timers(of: $1).count }
        guard waiting > 0 else { return }
        toast("\(waiting == 1 ? "1 timer waits" : "\(waiting) timers wait") in \(change.left) until you switch back.")
    }
}
