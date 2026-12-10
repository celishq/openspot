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
                if landing == id { landing = nil }
                carry = SpotCarry(entry: entry, size: lifted.start)
                if isLibraryOpen {
                    carry?.scale = library.scale
                    carry?.grab = CGPoint(x: 0.5, y: 0.5)
                }
                selected = start
            }
        }
        pointerMove = translation
        guard let drag else { return }
        let moved = drag.capped(translation, within: isLibraryOpen ? .infinite : windowInPanel)
        let corner = inWindow(drag.homeRect.offsetBy(dx: moved.width, dy: moved.height).origin)
        if lift.origin != corner { lift.origin = corner }
        let isOver = drag.holds(movedBy: translation)
        if carry?.isOverPanel != isOver { carry?.isOverPanel = isOver }
        if isLibraryOpen { scaleCarry(at: CGRect(origin: corner, size: drag.homeRect.size)) }
        if isLibraryOpen, !library.session.showsHideDrop { change(.fade) { library.session.showsHideDrop = true } }
        let target = drag.holds(movedBy: translation) ? drag.cell(movedBy: moved) : drag.home
        follow(target, of: drag)
    }

    private func scaleCarry(at card: CGRect) {
        let scale = library.paneHolds(CGPoint(x: card.midX, y: card.midY)) ? library.scale : 1
        guard carry?.scale != scale else { return }
        change(.move) { carry?.scale = scale }
    }

    private func follow(_ target: PanelCell, of drag: SpotDrag) {
        guard target != drag.cell else { return stopDragWait() }
        afterRest(at: target) { self.land(at: target) }
    }

    func afterRest(at cell: PanelCell, _ land: @escaping @MainActor () -> Void) {
        guard cell != dragLanding?.cell else { return }
        stopDragWait()
        guard dragRest > .zero else { return land() }
        let delay = Delay()
        dragLanding = (cell, delay)
        delay.after(dragRest, leeway: .zero) { [weak self] in
            self?.dragLanding = nil
            land()
        }
    }

    private func endHideDrop() {
        guard library.session.showsHideDrop else { return }
        change(.fade) { library.session.showsHideDrop = false }
    }

    public var isOverHideDrop: Bool {
        library.session.showsHideDrop && carry?.isOverPanel == false
    }

    public func dropSpot(by translation: CGSize) {
        asOnePress {
            guard let drag else { return }
            endHideDrop()
            let isOut = isLibraryOpen && !drag.holds(movedBy: translation)
            if isOut, let entry = visible.first(where: { $0.id == drag.id }), takesOffPanel(entry) {
                stopDragWait()
                pointerMove = nil
                gesture = nil
                if landing != nil { landing = nil }
                return takeOffPanel(entry.id)
            }
            let target = drag.holds(movedBy: translation) ? drag.cell(movedBy: drag.capped(translation, within: windowInPanel)) : drag.home
            guard let landed = drag.moved(to: target), target != drag.home else { return cancelDrag() }
            stopDragWait()
            pointerMove = nil
            saveLayout(landed.layout, as: .move(entry(drag.id)?.spot.name ?? drag.id), selecting: drag.id, ending: {
                gesture = nil
                landing = drag.id
            }, landed: { self.endLanding(of: drag.id) })
        }
    }

    public func cancelDrag() {
        guard let drag else { return }
        endHideDrop()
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
    }

    func endLanding(of id: String) {
        if landing == id { landing = nil }
        if gesture == nil, carry?.entry.id == id { carry = nil }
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
        if library.session.showsHideDrop { library.session.showsHideDrop = false }
        stopDragWait()
        pointerMove = nil
        if gesture != nil { gesture = nil }
        if carry != nil { carry = nil }
        if landing != nil { landing = nil }
    }

    func stopDragWait() {
        dragLanding?.delay.cancel()
        dragLanding = nil
    }
}
