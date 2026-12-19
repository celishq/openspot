import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum TimelinePicture {
    static func run(path: String, isLight: Bool) -> Never {
        SpotPicture.start(isLight: isLight)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-timeline-\(UUID().uuidString)", isDirectory: true)
        let reel = TimelineReel.sample(in: folder, at: Date())
        reel.read()
        PictureFile.sealed.withLock { $0 = reel.pictures }
        PagePicture.save(SpotSheetWindow.make(pages: "Timeline", name: "timeline-window", size: SpotTokens.timelineWindowSize, content: PagePicture.still(TimelineReelView(reel: reel, model: nil))), to: path, isLight: isLight, flattensGlass: true)
        NSApplication.shared.run()
        exit(0)
    }
}
