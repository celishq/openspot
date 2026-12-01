import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum PlaygroundPicture {
    private static let settle = 1.5
    private static let far = CGPoint(x: -9000, y: -9000)

    static func run(path: String, at place: String?, isLight: Bool) -> Never {
        SpotPicture.start(isLight: isLight)
        let guide = Bundle.main.url(forResource: "DOCS", withExtension: "md").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        let playground = Playground(guide: guide, frames: PlaygroundFrames(folder: AppPlaces.standard.playground))
        playground.read()
        guard playground.open(at: place) else {
            FileHandle.standardError.write(Data("`\(place ?? "")` is no page of the Playground.\n".utf8))
            exit(1)
        }
        let content = PlaygroundView(playground: playground)
            .environment(\.spotDrawsGlass, false)
            .environment(\.spotMoves, false)
        let window = SpotSheetWindow.make(pages: "Playground", name: "playground-window", content: content)
        window.appearance = NSAppearance(named: isLight ? .aqua : .darkAqua)
        window.setFrameOrigin(far)
        window.orderBack(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + settle) {
            MainActor.assumeIsolated {
                guard let frame = window.contentView?.superview, let bitmap = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { exit(1) }
                frame.cacheDisplay(in: frame.bounds, to: bitmap)
                exit(FileManager.default.createFile(atPath: path, contents: bitmap.representation(using: .png, properties: [:])) ? 0 : 1)
            }
        }
        NSApplication.shared.run()
        exit(0)
    }
}
