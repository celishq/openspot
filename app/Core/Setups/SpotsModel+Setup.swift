import Foundation

extension SpotsModel {
    public func settleSetup() async {
        await Self.settle(SetupFolder(places: files))
    }

    @concurrent
    private nonisolated static func settle(_ setups: SetupFolder) async {
        try? setups.settle()
    }

    func openSetup(_ url: URL) {
        Task {
            do {
                let setup = try await IncomingSetup.read(url, in: files, themes: ThemeFolder(config: files.config))
                closeSheet(moving: isShown)
                setupReview = SetupReview(setup: setup) { [weak self] in await self?.spotsChanged() }
                await reload()
                let moves = isShown
                host.present()
                pushFirst(SetupReview.id, moving: moves)
            } catch {
                toast(.failure("Openspot cannot open \(url.lastPathComponent). \(SpotError.reason(of: error))"))
            }
        }
    }

    func prepareSwitch() -> [String: OpenWork] {
        toasts.settleAll()
        return runs.openWork
    }

    func take(_ change: SetupChange, theme: Theme) async {
        if openSheetID.map({ change.stopped.contains($0) || change.changed.contains($0) }) == true { closeSheet(moving: isShown) }
        forgetArrangements()
        await reload()
        runs.restart(change.changed)
        rebuildEntries()
        take(theme)
        if change.name != change.left, config.keepsWallpapers, !config.setup.wallpapers.isEmpty, !host.show(config.setup.wallpapers) {
            toast(.failure("Openspot could not bring back the wallpaper of \(change.name). Check that its picture is still on your Mac."))
        }
        let waiting = change.stopped.reduce(0) { $0 + runs.timers(of: $1).count }
        guard waiting > 0 else { return }
        toast("\(waiting == 1 ? "1 timer waits" : "\(waiting) timers wait") in \(change.left) until you switch back.")
    }
}
