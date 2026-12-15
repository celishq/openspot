import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotCardPicture {
    private static let settle = 0.5
    private static let margin = SpotPictureStage<Color>.margin

    static func run(text: String, size: SpotSize, path: String) -> Never {
        SpotPicture.start()
        let output = Frame(text: text)
        let face = output.face
        guard face.draws(on: size) else {
            FileHandle.standardError.write(Data("The card has no drawing for the size \(size.name). Give a block a class for it, such as \(size.name):flex.\n".utf8))
            exit(1)
        }
        let card = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        let shape = SpotRoundShape(radius: SurfaceEdge(card: size).radius)
        let stage = SpotPictureStage(size: card, radius: SurfaceEdge(card: size).radius, seed: URL(fileURLWithPath: path).lastPathComponent) {
            CardTreeView(face: face, size: size)
                .padding(SpotTokens.cardPadding(for: size, isDrawn: true))
                .background(SpotTheme.ink.opacity(SpotTheme.fill), in: shape)
                .spotGlass(in: shape)
        }
        let picture = SpotPicture(of: stage, size: CGSize(width: card.width + 2 * margin, height: card.height + 2 * margin), path: path)
        Task { @MainActor in
            for picture in WebPictures.named(in: text) { _ = await WebPictures.shared.path(of: picture) }
            picture.save(after: settle)
        }
        NSApplication.shared.run()
        exit(0)
    }

    static func run(spot id: String, sample name: String, size: SpotSize, path: String, isLight: Bool) -> Never {
        SpotPicture.start(isLight: isLight)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        Task { @MainActor in
            await model.reload()
            guard let spot = model.pictured(id)?.spot else {
                FileHandle.standardError.write(Data("Openspot has no spot \(id). Run `openspot check spots` to see each file that does not load.\n".utf8))
                exit(1)
            }
            guard let sample = SpotSample.named(name, of: spot) else {
                FileHandle.standardError.write(Data("\(SpotSample.missing(name, of: spot))\n".utf8))
                exit(1)
            }
            let state = SpotState(output: sample.frame, header: spot.headerState)
            guard sample.frame.face.draws(on: size) || sample.frame.root?.value("detail") != nil else {
                FileHandle.standardError.write(Data("The sample \(sample.id) has no drawing for the size \(size.name). Give a block a class for it, such as \(size.name):flex.\n".utf8))
                exit(1)
            }
            for view in spot.views.values { await SpotViews.shared.load(view) }
            let card = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
            let stage = SpotPictureStage(size: card, radius: SurfaceEdge(card: size).radius, seed: URL(fileURLWithPath: path).lastPathComponent) {
                CardPreview(spot: spot, face: sample.frame.face, size: size, scale: 1, state: state)
                    .background { SpotCardShadow(shape: SpotRoundShape(radius: SurfaceEdge(card: size).radius)) }
            }
            SpotPicture(of: stage, size: CGSize(width: card.width + 2 * margin, height: card.height + 2 * margin), path: path).save(after: settle)
        }
        NSApplication.shared.run()
        exit(0)
    }

    static func run(spot id: String, size: SpotSize, path: String, isLight: Bool) -> Never {
        SpotPicture.start(isLight: isLight)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        Task { @MainActor in
            await model.reload()
            guard let entry = model.pictured(id) else {
                FileHandle.standardError.write(Data("Openspot has no card for \(id). Run `openspot check spots` to see each file that does not load.\n".utf8))
                exit(1)
            }
            let draw = {
                let card = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
                let shown = model.pictured(id) ?? entry
                let stage = SpotPictureStage(size: card, radius: SurfaceEdge(card: size).radius, seed: URL(fileURLWithPath: path).lastPathComponent) {
                    SpotCardView(entry: shown, size: size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
                        .environment(\.spotIsShown, true)
                }
                SpotPicture(of: stage, size: CGSize(width: card.width + 2 * margin, height: card.height + 2 * margin), path: path).save(after: settle)
            }
            if let run = model.runsByID[id], entry.spot.showsState {
                run.afterAnswer(draw)
            } else {
                draw()
            }
        }
        NSApplication.shared.run()
        exit(0)
    }
}
