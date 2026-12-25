import OpenspotCore
import SwiftUI

struct HubSideToggle: View {
    let model: SpotsModel
    let edge: HorizontalEdge

    var body: some View {
        let hub = model.hub
        let isList = edge == .leading
        let isShown = isList ? hub.pane.isListShown : hub.pane.isShown
        let words = "\(isShown ? "Hide" : "Show") \(isList ? "Sidebar" : "Panel")"
        Button {
            if isList { model.showList(!isShown) } else { model.togglePane() }
        } label: {
            HubFootLabel(symbol: isList ? "sidebar.left" : "sidebar.right")
        }
        .buttonStyle(.plain)
        .help(words)
        .accessibilityLabel(words)
    }
}
