import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum PagePicture {
    private static let settle = 1.5
    private static let far = CGPoint(x: -9000, y: -9000)

    static func still(_ view: some View) -> some View {
        view
            .environment(\.spotDrawsGlass, false)
            .environment(\.spotMoves, false)
    }

    static func save(_ window: SpotSheetWindow, to path: String, isLight: Bool) {
        window.appearance = NSAppearance(named: isLight ? .aqua : .darkAqua)
        window.setFrameOrigin(far)
        window.orderBack(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + settle) {
            MainActor.assumeIsolated {
                let shown = window.attachedSheet ?? window
                guard let frame = shown.contentView?.superview, let bitmap = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { exit(1) }
                frame.cacheDisplay(in: frame.bounds, to: bitmap)
                exit(FileManager.default.createFile(atPath: path, contents: bitmap.representation(using: .png, properties: [:])) ? 0 : 1)
            }
        }
    }
}
