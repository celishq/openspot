import Foundation

extension SpotRuns {
    func watchFolders() {
        let folders = hasQuit ? [] : Set(byID.values.flatMap { chosenFolders(of: $0.spot) })
        guard folders != folderWatch?.folders ?? [] else { return }
        folderWatch?.stop()
        folderWatch = nil
        guard !folders.isEmpty else { return }
        let watch = FolderWatch(folders, clock: clock) { [weak self] folder in
            Task { @MainActor in self?.folderChanged(folder) }
        }
        folderWatch = watch
        watch.start()
    }

    private func folderChanged(_ folder: String) {
        guard !hasQuit else { return }
        tell(EventName.folderChange, folder) { chosenFolders(of: $0).contains(folder) }
    }

    private func chosenFolders(of spot: Spot) -> [String] {
        guard spot.triggers.aloneEvents.contains(EventName.folderChange) else { return [] }
        let folders = Set(spot.settings.filter { $0.parameter.takes.contains(Thing.ContentType.folder.rawValue) }.map(\.id))
        return FieldValues(of: spot, in: settings, secrets: [:]).settings.filter { folders.contains($0.key) }.map { ($0.value as NSString).expandingTildeInPath }
    }
}
