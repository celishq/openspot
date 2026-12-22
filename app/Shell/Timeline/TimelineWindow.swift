import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum TimelineWindow {
    private static var kept: (reel: TimelineReel, window: SpotSheetWindow)?

    static func show(model: SpotsModel, spot: String?) async {
        let (reel, window) = kept ?? make(model: model)
        kept = (reel, window)
        reel.show(spot: spot)
        if model.isShown { model.host.dismiss() }
        window.show()
        await reel.open()
    }

    private static func make(model: SpotsModel) -> (TimelineReel, SpotSheetWindow) {
        let reel = TimelineReel(runs: model.runs) { [model] reason in await model.allows(reason) }
        let window = SpotSheetWindow.make(pages: "Timeline", name: "timeline-window", size: SpotTokens.timelineWindowSize, content: TimelineReelView(reel: reel, model: model))
        window.closed = { kept = nil }
        return (reel, window)
    }
}
