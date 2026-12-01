import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum PlaygroundPicture {
    static func run(path: String, at place: PlaygroundPlace?, isLight: Bool) -> Never {
        SpotPicture.start(isLight: isLight)
        let playground = Playground(guide: SpotMac().mac.guide, examples: SpotMac().mac.frames, frames: PlaygroundFrames(folder: AppPlaces.standard.playground))
        playground.read()
        guard playground.open(at: place) else {
            FileHandle.standardError.write(Data("`\(place?.place ?? "")` is no page of the Playground.\n".utf8))
            exit(1)
        }
        PagePicture.save(SpotSheetWindow.make(pages: "Playground", name: "playground-window", size: SpotTokens.playgroundWindowSize, content: PagePicture.still(PlaygroundView(playground: playground))), to: path, isLight: isLight)
        NSApplication.shared.run()
        exit(0)
    }
}
