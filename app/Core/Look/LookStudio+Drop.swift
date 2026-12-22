import CoreGraphics
import Foundation

extension LookStudio {
    private static let middle = CGPoint(x: SkinSticker.middle, y: SkinSticker.middle)

    public var takesDrop: Bool {
        model.isLookShown && (model.lookCard != nil || model.settingsBook.lookEdit != nil)
    }

    public var dropTarget: LookTarget {
        guard let spot = model.lookCard else { return .panel }
        return target.flatMap { $0.spot == spot ? $0 : nil } ?? .card(spot)
    }

    public func takesDrop(on frame: LookFrame?) -> Bool {
        guard let frame else { return model.lookCard == nil }
        return model.lookCard != nil && (!isAlone || model.lookFrame == frame)
    }

    public func drop(_ picture: URL, as kind: PictureLibrary.Kind, at point: CGPoint, in rooms: [LookFrame?: CGRect]) async {
        let target = dropTarget
        switch kind {
        case .stickers:
            await add(sticker: picture, to: target, at: place(of: point, in: rooms))
        case .pictures:
            await aim(at: target)
            _ = await shelf.wear(picture: picture)
            await shelf.refresh()
        }
    }

    public func add(sticker: URL, to target: LookTarget) async {
        await add(sticker: sticker, to: target, at: Self.middle)
    }

    private func add(sticker: URL, to target: LookTarget, at place: CGPoint) async {
        let isPanel = target == .panel, frame = frame(of: target)
        await aim(at: target)
        let isAdded = await shelf.addSticker(sticker, part: isPanel ? .panel : .cards, x: place.x, y: place.y, on: frame)
        await shelf.refresh()
        guard isAdded, let added = shelf.skin?.stickers.last else { return }
        model.pickSticker(added.id, onCard: !isPanel)
    }

    private func place(of point: CGPoint, in rooms: [LookFrame?: CGRect]) -> CGPoint {
        if model.lookCard == nil {
            guard let room = rooms[nil], !room.isEmpty else { return Self.middle }
            return Self.share(of: point, in: room)
        }
        let room = model.lookFrames.filter { takesDrop(on: $0) }.compactMap { rooms[$0] }.first { $0.contains(point) }
        return room.map { Self.share(of: point, in: $0) } ?? Self.middle
    }

    private static func share(of point: CGPoint, in room: CGRect) -> CGPoint {
        CGPoint(x: min(max((point.x - room.minX) / room.width, 0), 1), y: min(max((point.y - room.minY) / room.height, 0), 1))
    }

    private func frame(of target: LookTarget) -> LookFrame? {
        guard target != .panel, let id = target.spot ?? target.id else { return nil }
        if model.lookCard == id {
            guard isAlone, let frame = model.lookFrame, frame != .menu else { return nil }
            return frame
        }
        return model.visible.first { $0.id == id }.map { .card($0.size) }
    }
}
