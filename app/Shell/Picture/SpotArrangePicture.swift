import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotArrangePicture {
    private static let settle = 0.8
    private static let screen = CGSize(width: 1440, height: 900)
    private static let windowTop: CGFloat = 40

    static func run(path: String, scene: PanelScene) -> Never {
        SpotPicture.start(isLight: scene.isLight)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        Task { @MainActor in
            await model.reload()
            model.panelWillShow()
            try? await Task.sleep(for: .milliseconds(300))
            await model.waitForShows()
            model.selected = -1
            model.arrange()
            if let search = scene.search { model.searchManage(search) }
            let origin = CGPoint(x: SpotTokens.arrangePanelLeft, y: windowTop)
            let seed = URL(fileURLWithPath: path).lastPathComponent
            let wallpaper = SpotWallpaper.picture(seed: seed, size: screen)
            let desktop = wallpaper.flatMap { DesktopPicture(image: $0, screen: CGRect(origin: .zero, size: screen), rect: CGRect(origin: .zero, size: screen)) }
            let soft = wallpaper.flatMap { $0.softened(sigma: SpotTokens.coverBlur * 8) }.flatMap { DesktopPicture(image: $0, screen: CGRect(origin: .zero, size: screen), rect: CGRect(origin: .zero, size: screen)) }
            let picture = ZStack(alignment: .topLeading) {
                SpotArrangeView(model: model, size: screen, windowOrigin: origin, desktop: desktop, soft: soft)
                SpotsView(model: model)
                    .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
                    .offset(x: origin.x, y: origin.y)
                SpotCarriedCard(model: model, windowOrigin: origin)
                SpotArrangePages(model: model, size: screen)
            }
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
            .clipped()
            .environment(\.spotIsShown, true)
            SpotPicture(of: picture, size: screen, path: path).save(after: settle)
        }
        NSApplication.shared.run()
        exit(0)
    }
}
