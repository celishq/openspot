import AppKit
import OpenspotCore

extension OpenspotApp: PanelSystem {
    func applyConfig(_ config: Config) {
        keys.apply(config)
    }

    func setEntryKey(on isOn: Bool) {
        keys.setEntry(on: isOn)
    }

    func hold(_ keys: [GlobalKey]) {
        self.keys.hold(keys)
    }

    func paint(_ colours: Theme.Colours, corners: Theme.Radius) {
        SpotLoadedTheme.shared.paint(colours, corners: corners)
        SpotSkinCoat.shared.repaint()
    }

    func takeAppearance() {
        model.runs.take(appearance: SpotTheme.isDark(panel?.appearance ?? NSApp.effectiveAppearance) ? .dark : .light)
        SpotSkinCoat.shared.repaint()
    }

    func wear(_ skin: Skin?) {
        SpotSkinCoat.shared.wear(skin) { [weak self] isLight in
            self?.panel?.appearance = isLight.flatMap { NSAppearance(named: $0 ? .aqua : .darkAqua) }
            self?.toast?.appearance = self?.panel?.appearance
            self?.takeAppearance()
        }
    }

    func wear(spots: [String: Skin]) {
        SpotSkinCoat.shared.wear(spots: spots)
    }
}
