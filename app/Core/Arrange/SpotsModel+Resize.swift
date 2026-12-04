import Foundation

extension SpotsModel {
    public func resizeSpot(_ id: String, by translation: CGSize, grip: CGPoint = CGPoint(x: SpotTokens.resizeHandle, y: SpotTokens.resizeHandle)) {
        guard isArranging, query.isEmpty, drag == nil else { return }
        if resize?.id != id {
            guard let index = visible.firstIndex(where: { $0.id == id }) else { return resizeShelfSpot(id, by: translation, grip: grip) }
            gesture = .size(SpotResize(id: id, index: index, placements: placements, choices: sizes(of: visible[index]), panel: panel))
            resizeGrip = grip
            selected = index
        }
        pointerMove = translation
        guard var resize else { return }
        let target = resize.nearest(to: resize.corner(movedBy: translation))
        guard target != resize.size else { return }
        resize.size = target
        change(.move) {
            gesture = .size(resize)
            updateVisible()
        }
    }

    private func resizeShelfSpot(_ id: String, by translation: CGSize, grip: CGPoint) {
        guard arranging == .full, pin == nil else { return }
        if shelfResize?.id != id {
            guard let size = shelf.size(of: id) else { return }
            gesture = .shelfSize(SizeChoice(id: id, start: size, choices: shelf.sizes(of: id)))
            resizedShelfCard = id
            resizeGrip = grip
        }
        pointerMove = translation
        guard var next = shelfResize else { return }
        let target = next.nearest(to: next.corner(movedBy: translation))
        guard target != next.size else { return }
        next.size = target
        change(.move) {
            gesture = .shelfSize(next)
            shelf.resize(id, to: target)
        }
    }

    public var resizeSize: SpotSize? {
        resize?.size ?? shelfResize?.size
    }

    public var resizePointer: CGPoint? {
        guard let choice = resize?.choice ?? shelfResize, let move = pointerMove, let rect = choice.rect(of: choice.size) else { return nil }
        let pointer = choice.corner(movedBy: move)
        return CGPoint(x: pointer.x - rect.maxX + resizeGrip.x, y: pointer.y - rect.maxY + resizeGrip.y)
    }

    public func dropResize() {
        asOnePress {
            if shelfResize != nil { return dropShelfResize() }
            guard let resize else { return }
            pointerMove = nil
            guard resize.size != resize.start else { return cancelResize() }
            saveLayout(resize.layout(of: resize.size), selecting: resize.id, ending: { gesture = nil }, landed: { self.endQuickArranging() })
        }
    }

    private func dropShelfResize() {
        guard let resize = shelfResize else { return }
        pointerMove = nil
        guard resize.size != resize.start else { return cancelResize() }
        save { $0.set(size: resize.size, of: resize.id) }
        change(.move) {
            gesture = nil
            resizedShelfCard = nil
            rebuildEntries()
            shelf.resize(resize.id, to: nil)
        }
    }

    public func cancelResize() {
        if let shelved = shelfResize {
            pointerMove = nil
            return change(.move) {
                gesture = nil
                resizedShelfCard = nil
                shelf.resize(shelved.id, to: nil)
            }
        }
        guard resize != nil else { return }
        pointerMove = nil
        change(.move) {
            gesture = nil
            updateVisible()
        }
        endQuickArranging()
    }
}
