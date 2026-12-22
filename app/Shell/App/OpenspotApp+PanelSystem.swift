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
    }
}
