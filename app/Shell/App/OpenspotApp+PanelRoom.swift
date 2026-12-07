import AppKit
import OpenspotCore

extension OpenspotApp: PanelRoom {
    func layOut(_ layout: Theme.Layout) {
        SpotLoadedTheme.shared.lay(layout)
        panel?.layOut()
    }

    func widen() {
        SpotLoadedTheme.shared.widen()
        panel?.layOut()
    }

    func arrange(_ isOn: Bool) {
        panel?.arrange(isOn)
    }

    func resetPlace() {
        panel?.resetPlace()
    }
}
