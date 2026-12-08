import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SettingsPicture {
    static func run(path: String, at place: String?, isLight: Bool, isSmallest: Bool) -> Never {
        SpotPicture.start(isLight: isLight)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        var mac = SpotMac().mac
        mac.reads = SpotReads(frontApp: { nil })
        model.runs.api = CommandAPI(mac: mac, places: model.files, runs: model.runs)
        Task { @MainActor in
            await model.reload()
            model.panelWillShow()
            await model.waitForShows()
            await model.settingsBook.read()
            if let place { model.settingsBook.land(SettingsPlace(place: place) ?? .general) }
            draw(model: model, isLight: isLight, isSmallest: isSmallest, to: path)
        }
        NSApplication.shared.run()
        exit(0)
    }

    private static func draw(model: SpotsModel, isLight: Bool, isSmallest: Bool, to path: String) {
        let size = isSmallest ? CGSize(width: SpotTokens.settingsPageMinWidth, height: SpotTokens.settingsWindowMinSize.height) : SpotTokens.settingsWindowSize
        PagePicture.save(SpotSheetWindow.make(settings: model, size: size, content: PagePicture.still(SettingsView(model: model))), to: path, isLight: isLight)
    }
}
