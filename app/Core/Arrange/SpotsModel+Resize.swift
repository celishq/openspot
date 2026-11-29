import Foundation

extension SpotsModel {
    public func resizeSpot(_ id: String, by translation: CGSize, grip: CGPoint = CGPoint(x: SpotTokens.resizeHandle, y: SpotTokens.resizeHandle)) {
        guard isEditing, query.isEmpty, drag == nil else { return }
        if resize?.id != id {
            guard let index = visible.firstIndex(where: { $0.id == id }) else { return resizeShelfSpot(id, by: translation, grip: grip) }
            gesture = .size(SpotResize(id: id, index: index, placements: placements, choices: sizes(of: visible[index]), grid: grid))
            resizeGrip = grip
            selected = index
        }
        pointerMove = translation
        guard var resize else { return }
        let target = resize.nearest(to: resize.corner(movedBy: translation))
        guard target != resize.size else { return }
        resize.size = target
        change(.edit) {
            gesture = .size(resize)
            updateVisible()
        }
    }

    private func resizeShelfSpot(_ id: String, by translation: CGSize, grip: CGPoint) {
        guard isArranging, pin == nil else { return }
        if shelfResize?.id != id {
            guard let size = shelf.size(of: id) else { return }
            let choices = shelf.choices(of: id)
            let columns = choices.map(\.columns).max() ?? size.columns
            let grid = GridLayout(columns: columns, rows: SpotSize.all.map(\.rows).max() ?? size.rows)
            shelfResize = SpotResize(id: id, index: 0, placements: [SpotPlacement(index: 0, row: 0, column: 0, size: size)], choices: choices, grid: grid)
            resizedShelfCard = id
            resizeGrip = grip
        }
        pointerMove = translation
        guard var next = shelfResize else { return }
        let target = next.nearest(to: next.corner(movedBy: translation))
        guard target != next.size else { return }
        next.size = target
        shelfResize = next
        change(.edit) { shelf.resize(id, to: target) }
    }

    public var resizeSize: SpotSize? {
        resize?.size ?? shelfResize?.size
    }

    public var resizePointer: CGPoint? {
        guard let resize = resize ?? shelfResize, let move = pointerMove, let rect = resize.placement(of: resize.size)?.rect else { return nil }
        let pointer = resize.corner(movedBy: move)
        return CGPoint(x: pointer.x - rect.maxX + resizeGrip.x, y: pointer.y - rect.maxY + resizeGrip.y)
    }

    public func dropResize() {
        asOnePress {
            if shelfResize != nil { return dropShelfResize() }
            guard let resize else { return }
            pointerMove = nil
            guard resize.size != resize.start else { return cancelResize() }
            saveLayout(resize.layout(of: resize.size), selecting: resize.id, ending: { gesture = nil }, landed: { self.endKeyEditing() })
        }
    }

    private func dropShelfResize() {
        guard let resize = shelfResize else { return }
        pointerMove = nil
        guard resize.size != resize.start else { return cancelResize() }
        save { $0.set(size: resize.size, of: resize.id) }
        shelfResize = nil
        change(.edit) {
            resizedShelfCard = nil
            rebuildEntries()
            shelf.resize(resize.id, to: nil)
        }
    }

    public func cancelResize() {
        if let shelved = shelfResize {
            pointerMove = nil
            shelfResize = nil
            return change(.edit) {
                resizedShelfCard = nil
                shelf.resize(shelved.id, to: nil)
            }
        }
        guard resize != nil else { return }
        pointerMove = nil
        change(.edit) {
            gesture = nil
            updateVisible()
        }
        endKeyEditing()
    }
}
