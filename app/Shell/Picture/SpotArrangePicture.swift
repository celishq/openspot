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
            if let search = scene.search { model.searchShelf(search) }
            let origin = CGPoint(x: ((screen.width - SpotTokens.windowWidth) / 2).rounded(), y: windowTop)
            model.shelf.place(screen: screen, windowOrigin: origin)
            if let id = scene.swap { lift(id, in: model) }
            let seed = URL(fileURLWithPath: path).lastPathComponent
            let desktop = SpotWallpaper.picture(seed: seed, size: screen).map { DesktopPicture(image: $0, screen: CGRect(origin: .zero, size: screen), rect: CGRect(origin: .zero, size: screen)) }
            let soft = desktop.flatMap { $0.image.softened(sigma: SpotTokens.coverBlur * 8) }.map { DesktopPicture(image: $0, screen: CGRect(origin: .zero, size: screen), rect: CGRect(origin: .zero, size: screen)) }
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

    private static func lift(_ id: String, in model: SpotsModel) {
        guard let card = model.placements.last else { return }
        let panel = SpotTokens.panelOrigin()
        guard let start = model.shelf.origin(of: id) else {
            FileHandle.standardError.write(Data("\(id) is not on the shelf, so --swap cannot lift it.\n".utf8))
            exit(1)
        }
        let target = CGPoint(x: panel.x + card.rect.minX + SpotTokens.cell / 3, y: panel.y + card.rect.minY + SpotTokens.cell / 3)
        model.dragShelfSpot(id, by: CGSize(width: target.x - start.x, height: target.y - start.y))
    }
}
