import AppKit
import OpenspotCore
import SwiftUI

struct StoreSpotMenu: View {
    let store: Store
    let model: SpotsModel?
    let id: String
    let spot: Spot
    let isCore: Bool
    let opens: Bool
    var link: URL?

    var body: some View {
        if let model {
            if opens {
                Button("Open") { model.openSpot(id) }
            }
            if model.hasSettings(ofSpot: id) {
                Button("Settings") { model.openSettings(ofSpot: id) }
            }
        }
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([spot.url.deletingLastPathComponent()]) }
        if let link {
            Button("Copy Link") {
                do {
                    try SpotClipboard().copy(text: link.absoluteString)
                    model?.toast("Copied the link to \(spot.name).")
                } catch {
                    model?.toast(.failure(SpotsModel.reason(error)))
                }
            }
        }
        if !isCore, let model {
            Divider()
            Button("Remove", role: .destructive) { model.removeSpot(id) }
        }
    }
}
