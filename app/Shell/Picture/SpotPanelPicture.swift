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
            model.selection = .nothing
            if let spot = scene.opened {
                model.press(spot)
                try? await Task.sleep(for: .milliseconds(300))
                await model.waitForShows()
                guard model.openSheetID == spot, !scene.showsPeek || model.togglePeek(of: spot) else {
                    FileHandle.standardError.write(Data("Openspot can't open \(scene.showsPeek ? "a peek" : "the sheet") of \(spot). Run `openspot check spots` to see each file that does not load.\n".utf8))
                    exit(1)
                }
            }
            if scene.arranging == .quick, let first = model.placements.first {
                model.hold([.command])
                model.point(at: .panel(CGPoint(x: first.rect.midX, y: first.rect.midY)))
            }
            let room = scene.search == nil ? 0 : CGFloat(SpotTokens.fieldLineLimit - 1) * SpotType.inputLine
            let cards = SpotPlacement.height(of: model.placements)
            let reach = scene.arranging == .quick ? max(cards, model.openRows.height) : cards
            let sheet = scene.opened.flatMap { model.runsByID[$0]?.sheetRect }
            let bottom = max(PanelHeight.whole(cards: reach, fieldRoom: room), sheet.map { $0.maxY + SpotTokens.halo } ?? 0)
            model.take(roomBelow: max(bottom - SpotTokens.sevenRowHeight, 0))
            let width = max(SpotTokens.windowWidth, model.peekPane.rect.map { $0.maxX + SpotTokens.halo } ?? 0)
            let size = CGSize(width: width, height: min(bottom, max(model.panelHeight.window, sheet == nil ? 0 : bottom)))
            let seed = URL(fileURLWithPath: path).lastPathComponent
            let panel = ZStack(alignment: .topLeading) {
                if !SpotPicture.isOnScreen {
                    SpotWallpaper(seed: seed)
                    SpotWallpaper.blurred(seed: seed, size: size)
                        .overlay(Color.black.opacity(SpotWallpaper.glassShade))
                        .overlay(SpotTheme.glass)
                        .mask { PanelGlassShapes(model: model, sheet: sheet, size: size) }
                }
                SpotsView(model: model)
                    .frame(width: SpotTokens.windowWidth, height: model.panelHeight.window, alignment: .topLeading)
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
    let sheet: CGRect?
    let size: CGSize

    var body: some View {
        let origin = model.panelOrigin(scrollOffset: model.panelScroll)
        let cards = [(model.fieldRect, SurfaceEdge(card: .strip).radius)] + model.placements.map {
            ($0.rect.offsetBy(dx: origin.x, dy: origin.y), SurfaceEdge(card: $0.size).radius)
        }
        let shapes = sheet.map { [$0, model.peekPane.rect].compactMap { $0 }.map { ($0, SurfaceEdge.sheet.radius) } } ?? cards
        ZStack(alignment: .topLeading) {
            ForEach(Array(shapes.enumerated()), id: \.offset) { _, shape in
                SpotRoundShape(radius: shape.1)
                    .frame(width: shape.0.width, height: shape.0.height)
                    .offset(x: shape.0.minX, y: shape.0.minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}
