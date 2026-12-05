import Foundation

extension SpotsModel {
    public func dragSpot(_ id: String, by translation: CGSize) {
        guard isArranging, query.isEmpty, resize == nil else { return }
        if drag?.id != id {
            guard let start = visible.firstIndex(where: { $0.id == id }) else { return }
            let entry = visible[start]
            let lifted = SpotDrag(id: id, index: start, placements: placements, panel: panel, choices: sizes(of: entry))
            stopDragWait()
            tip = nil
            change(.move) {
                gesture = .move(lifted)
                carry = SpotCarry(entry: entry, size: lifted.start)
                selected = start
            }
        }
        pointerMove = translation
        guard let drag else { return }
        let moved = drag.capped(translation, within: arranging == .full ? .infinite : windowInPanel)
        if lift.offset != moved { lift.offset = moved }
        let corner = inWindow(drag.homeRect.offsetBy(dx: moved.width, dy: moved.height).origin)
        if lift.origin != corner { lift.origin = corner }
        let target = drag.holds(movedBy: translation) ? drag.cell(movedBy: moved) : drag.home
        follow(target, of: drag)
    }

    private func follow(_ target: PanelCell, of drag: SpotDrag) {
        guard target != drag.cell else { return stopDragWait() }
        afterRest(at: target) { self.land(at: target) }
    }

    func afterRest(at cell: PanelCell, _ land: @escaping @MainActor () -> Void) {
        guard cell != dragTarget else { return }
        stopDragWait()
        guard dragRest > .zero else { return land() }
        dragTarget = cell
        let rest = dragRest
        dragWait = Task { [weak self] in
            try? await Task.sleep(for: rest)
            guard !Task.isCancelled, let self, self.dragTarget == cell else { return }
            self.dragWait = nil
            self.dragTarget = nil
            land()
        }
    }

    public func dropSpot(by translation: CGSize) {
        asOnePress {
            guard let drag else { return }
            let isOut = host.isPointerOverWindow || (arranging == .full && !drag.holds(movedBy: translation))
            if isOut, let entry = visible.first(where: { $0.id == drag.id }), takesOffPanel(entry) {
                let corner = SpotTokens.panelOrigin(scrollOffset: panelScroll)
                let slot = shelf.slot(at: CGPoint(x: corner.x + drag.homeRect.minX + translation.width, y: corner.y + drag.homeRect.minY + translation.height), size: entry.size)
                stopDragWait()
                pointerMove = nil
                gesture = nil
                if landing != nil { landing = nil }
                return takeOffPanel(entry.id, to: slot)
            }
            let target = drag.holds(movedBy: translation) ? drag.cell(movedBy: drag.capped(translation, within: windowInPanel)) : drag.home
            guard let landed = drag.moved(to: target), target != drag.home else { return cancelDrag() }
            stopDragWait()
            pointerMove = nil
            saveLayout(landed.layout, selecting: drag.id, ending: {
                gesture = nil
                landing = drag.id
            }, landed: { self.endLanding(of: drag.id) })
        }
    }

    public func cancelDrag() {
        guard let drag else { return }
        stopDragWait()
        pointerMove = nil
        change(.move, {
            gesture = nil
            landing = drag.id
            updateVisible()
            selected = drag.index
            carryHome()
        }, completion: { self.endLanding(of: drag.id) })
    }

    func carryHome() {
        guard let id = carry?.entry.id, let index = visible.firstIndex(where: { $0.id == id }), placements.indices.contains(index) else { return }
        lift.origin = inWindow(placements[index].rect.origin)
        carry?.isLanding = true
        carry?.isOverShelf = false
    }

    func carryToShelf() {
        guard let id = carry?.entry.id, let origin = shelf.origin(of: id) else { return }
        lift.origin = origin
        if let size = shelf.size(of: id), carry?.size != size { carry?.size = size }
        carry?.isLanding = true
        carry?.isOverShelf = true
        landing = id
    }

    func endLanding(of id: String) {
        if landing == id { landing = nil }
        if drag == nil, carry?.entry.id == id { carry = nil }
        if drag == nil, lift.offset != .zero { lift.offset = .zero }
        endQuickArranging()
    }

    private var windowInPanel: CGRect {
        let origin = SpotTokens.panelOrigin()
        return windowInFrame.offsetBy(dx: -origin.x, dy: -origin.y)
    }

    private var windowInFrame: CGRect {
        SpotTokens.windowFrame.insetBy(dx: SpotTokens.padding, dy: SpotTokens.padding)
    }

    private func inWindow(_ point: CGPoint) -> CGPoint {
        let origin = SpotTokens.panelOrigin()
        return CGPoint(x: point.x + origin.x, y: point.y + origin.y)
    }

    private func land(at target: PanelCell) {
        dragTarget = nil
        guard let next = drag?.moved(to: target) else { return }
        change(.move) {
            gesture = .move(next)
            updateVisible()
        }
    }

    public func panelScrolled(to offset: CGFloat) {
        guard panelScroll != offset else { return }
        panelScroll = offset
        followPanelScroll()
        if tip != nil { tip = nil }
    }

    func dropGesture() {
        stopDragWait()
        pointerMove = nil
        if gesture != nil { gesture = nil }
        if carry != nil { carry = nil }
        if landing != nil { landing = nil }
        if lift.offset != .zero { lift.offset = .zero }
    }

    func stopDragWait() {
        dragWait?.cancel()
        dragWait = nil
        dragTarget = nil
    }
}
