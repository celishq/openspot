import Foundation

extension SpotsModel {
    static let openAgain = "Close and open Openspot to see the whole theme."

    public func take(_ theme: Theme) {
        host.paint(theme.colours, corners: SpotTokens.layout.radius)
        defer { takenTheme = theme }
        guard isPanelHidden else {
            if theme != takenTheme { toast(ToastNote(words: Self.openAgain)) }
            heldLayout = theme.layout
            return
        }
        lay(theme.layout)
    }

    func widen() {
        guard apply(laidOut ?? Theme.Layout()) else { return }
        showVisible()
        takePlacements()
        if arranging == .library {
            placingLibrary { library.fit(pane: SpotTokens.libraryPaneWidth) }
            saveColumns()
        }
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
