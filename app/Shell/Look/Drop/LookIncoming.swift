import Foundation
import Observation
import OpenspotCore

@MainActor @Observable
final class LookIncoming {
    private(set) var kind: PictureLibrary.Kind?
    @ObservationIgnored var rooms: [LookFrame?: CGRect] = [:]
    @ObservationIgnored private var reading: Task<Void, Never>?
    @ObservationIgnored private var landed: Int?

    func enter(_ picture: URL, of drag: Int, in model: SpotsModel) {
        guard reading == nil, drag != landed else { return }
        reading = Task {
            let read = await Self.kind(of: picture, in: model)
            if !Task.isCancelled, kind != read { kind = read }
        }
    }

    func leave() {
        reading?.cancel()
        reading = nil
        if kind != nil { kind = nil }
    }

    func land(_ drag: Int) {
        landed = drag
        leave()
    }

    func take(_ picture: URL, at point: CGPoint, in model: SpotsModel) {
        let rooms = rooms
        Task {
            guard let kind = await Self.kind(of: picture, in: model) else { return }
            let studio = model.lookStudio
            await studio.drop(picture, as: kind, at: point, in: rooms)
            let picking = LookPicking.shared
            if picking.isChoosing { picking.take(studio.shelf.skin?.picture) }
            if kind == .pictures, let skin = studio.shelf.skin { await LookMaterialCard.warm(skin) }
        }
    }

    private static func kind(of picture: URL, in model: SpotsModel) async -> PictureLibrary.Kind? {
        guard let read = await Task.detached(operation: { PictureLibrary.readKind(of: picture) }).value else { return nil }
        if LookPicking.shared.isChoosing { return .pictures }
        let target = model.lookCard.map { LookTarget.card($0) } ?? .panel
        return LookTabs.shared.tab(of: target) == .stickers ? .stickers : read
    }
}
