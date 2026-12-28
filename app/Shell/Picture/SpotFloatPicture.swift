import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotFloatPicture {
    private static let settle = 0.8
    private static let limit: TimeInterval = 10

    static func run(path: String, scene: FloatScene) -> Never {
        SpotPicture.start(isLight: scene.isLight)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        Task { @MainActor in
            await model.reload()
            guard model.stage(scene) else {
                FileHandle.standardError.write(Data("Openspot has no spot \(scene.spot) with a sheet. Run `openspot check spots` to see each file that does not load.\n".utf8))
                exit(1)
            }
            let end = Date(timeIntervalSinceNow: limit)
            while !model.isStaged(scene), Date() < end { try? await Task.sleep(for: .milliseconds(50)) }
            guard model.isStaged(scene) else {
                FileHandle.standardError.write(Data("The float of \(scene.spot) never showed\(scene.showsPeek ? " a peek" : " its sheet").\n".utf8))
                exit(1)
            }
            let kind = model.runs.floats[scene.spot] ?? .window
            if kind == .window {
                PagePicture.save(FloatWindow(model: model, id: scene.spot), to: path, isLight: scene.isLight)
                return
            }
            let size = model.floatWindow(of: scene.spot)
            let stage = SpotPictureStage(size: size, radius: SurfaceEdge.sheet.radius, seed: URL(fileURLWithPath: path).lastPathComponent) {
                SpotFloatView(model: model, id: scene.spot, kind: kind) { _ in }
            }
            let margin = SpotPictureStage<Color>.margin
            SpotPicture(of: stage, size: CGSize(width: size.width + 2 * margin, height: size.height + 2 * margin), path: path).save(after: settle)
        }
        NSApplication.shared.run()
        exit(0)
    }
}
