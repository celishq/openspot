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
        var mac = SpotMac().mac
        mac.reads = SpotReads(frontApp: { nil })
        model.runs.api = CommandAPI(mac: mac, places: model.files, runs: model.runs)
        Task { @MainActor in
            await model.reload()
            model.panelWillShow()
            try? await Task.sleep(for: .milliseconds(300))
            await model.waitForShows()
            model.selected = -1
            model.arrange()
            await model.settingsBook.read()
            if let at = scene.at {
                let parts = at.split(separator: "/", maxSplits: 1).map(String.init)
                if let place = ManagePlace(rawValue: parts[0]) {
                    for _ in 0..<50 where model.manage.items(of: place).isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
                    model.open(place: place)
                }
                if parts.count > 1 { model.pick(parts[1]) }
            }
            if let view = scene.view { model.show(layout: view) }
            if let grouping = scene.grouping { model.show(grouping: grouping) }
            if scene.isOpen, let id = model.manage.picked { model.openItem(id) }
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
