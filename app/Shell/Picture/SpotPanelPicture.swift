import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotPanelPicture {
    private static let settle = 0.8

    static func run(path: String, scene: PanelScene = PanelScene()) -> Never {
        SpotPicture.start(isLight: scene.isLight)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        Task { @MainActor in
            await model.reload()
            model.settleNewCards()
            model.panelWillShow()
            try? await Task.sleep(for: .milliseconds(300))
            await model.waitForShows()
            for run in model.runsByID.values {
                guard let sample = SpotSample.read(in: run.spot.folder, kinds: run.spot.kinds, count: 1).first else { continue }
                await run.show(sample)
            }
            try? await Task.sleep(for: .milliseconds(300))
            await model.waitForShows()
            if let search = scene.search {
                model.search(search)
                try? await Task.sleep(for: .milliseconds(300))
                await model.waitForShows()
            }
            model.selected = -1
            if scene.arranging == .quick, let first = model.placements.first {
                model.hold([.command])
                model.point(at: .panel(CGPoint(x: first.rect.midX, y: first.rect.midY)))
            }
            let room = scene.search == nil ? 0 : CGFloat(SpotTokens.fieldLineLimit - 1) * SpotType.inputLine
            let shapes = [(SpotFieldView.rect, SurfaceEdge(card: .strip).radius)] + model.placements.map {
                ($0.rect.offsetBy(dx: SpotTokens.halo, dy: SpotTokens.panelTop), SurfaceEdge(card: $0.size).radius)
            }
            let reach = scene.arranging == .quick ? SpotTokens.panelTop + model.panel.height : SpotTokens.panelTop
            let bottom = max(shapes.map(\.0.maxY).max() ?? SpotTokens.panelTop, reach) + room + SpotTokens.hintBlock + SpotTokens.halo
            let size = CGSize(width: SpotTokens.windowWidth, height: min(bottom, SpotTokens.windowHeight))
            let seed = URL(fileURLWithPath: path).lastPathComponent
            let panel = ZStack(alignment: .topLeading) {
                if !SpotPicture.isOnScreen {
                    SpotWallpaper(seed: seed)
                    SpotWallpaper.blurred(seed: seed, size: size)
                        .overlay(Color.black.opacity(SpotWallpaper.glassShade))
                        .overlay(SpotTheme.glass)
                        .mask { PanelGlassShapes(model: model, shapes: shapes, size: size) }
                }
                SpotsView(model: model)
                    .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipped()
            .environment(\.spotIsShown, true)
            SpotPicture(of: panel, size: size, path: path).save(after: settle)
        }
        NSApplication.shared.run()
        exit(0)
    }
}

private struct PanelGlassShapes: View {
    let model: SpotsModel
    let shapes: [(CGRect, CGFloat)]
    let size: CGSize

    var body: some View {
        let room = model.fieldRoom
        ZStack(alignment: .topLeading) {
            ForEach(Array(shapes.enumerated()), id: \.offset) { index, shape in
                let rect = index == 0 ? CGRect(x: shape.0.minX, y: shape.0.minY, width: shape.0.width, height: shape.0.height + room) : shape.0.offsetBy(dx: 0, dy: room)
                SpotRoundShape(radius: shape.1)
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}
