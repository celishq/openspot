import Foundation

extension SpotsModel {
    static let openAgain = "Close and open Openspot to see the whole theme."

    public func take(_ theme: Theme) {
        defer { takenTheme = theme }
        if lookBase != nil {
            lookBase = LookBase(laid: theme.layout.with(columns: panel.columns), held: nil)
            return
        }
        guard isPanelHidden || isHubOpen else {
            host.paint(theme.colours, corners: SpotTokens.layout.radius)
            if theme != takenTheme { toast(ToastNote(words: Self.openAgain)) }
            heldLayout = theme.layout
            return
        }
        lay(theme.layout)
        host.paint(theme.colours, corners: SpotTokens.layout.radius)
    }

    public func wear(_ skin: Skin?) {
        host.wear(skin)
    }

    public func wear(spots: [String: Skin]) {
        host.wear(spots: spots)
    }

    func gather(_ look: Look) async {
        await host.gather(look)
    }

    func wearGathered(_ look: Look) {
        wear(look.skin)
        wear(spots: look.cards)
        host.dropGathered()
    }

    func widen() {
        guard apply(laidOut ?? Theme.Layout()) else { return }
        showVisible()
        takePlacements()
        hub.fitCanvas()
        host.widen()
    }

    func lay(_ layout: Theme.Layout) {
        heldLayout = nil
        guard apply(layout), let laidOut else { return }
        takePlacements()
        host.layOut(laidOut)
    }

    private func apply(_ layout: Theme.Layout) -> Bool {
        let next = layout.with(columns: panel.columns)
        guard next != laidOut else { return false }
        laidOut = next
        SpotTokens.take(next)
        panelScroll = 0
        cardScroll = 0
        for run in runs.byID.values { run.layOut() }
        return true
    }
}
