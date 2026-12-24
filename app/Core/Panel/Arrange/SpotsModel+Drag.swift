import Foundation

extension SpotsModel {
    public func dragSpot(_ id: String, by translation: CGSize) {
        guard isArranging, query.isEmpty, resize == nil, letGo != id else { return }
        if drag?.id != id {
            guard let start = visible.firstIndex(where: { $0.id == id }) else { return }
            let entry = visible[start]
            let lifted = SpotDrag(id: id, index: start, placements: placements, panel: panel, choices: sizes(of: entry))
            pickUp(lifted, as: SpotCarry(entry: entry, size: lifted.start, scale: isHubOpen ? hub.scale : 1)) { selection = .card(start) }
        }
        pointerMove = translation
        guard let drag else { return }
        let moved = drag.capped(translation, within: isHubOpen ? .infinite : windowInPanel)
        let card = CGRect(origin: inWindow(drag.homeRect.offsetBy(dx: moved.width, dy: moved.height).origin), size: drag.homeRect.size)
        let isOver = drag.holds(movedBy: translation)
        let centre = CGPoint(x: card.midX, y: card.midY)
        bring(to: card.origin, isOverPanel: isOver, isScaled: isHubOpen && hub.paneHolds(centre))
        let isOverHideDrop = isHubOpen && !isOver && hub.dropHolds(centre)
        if carry?.isOverHideDrop != isOverHideDrop { carry?.isOverHideDrop = isOverHideDrop }
        if isHubOpen, !hub.session.showsHideDrop { change(.fade) { hub.session.showsHideDrop = true } }
        follow(isOver ? drag.cell(movedBy: moved) : drag.home, of: drag)
    }

    func pickUp(_ drag: SpotDrag, as next: SpotCarry, at corner: CGPoint? = nil, also: () -> Void = {}) {
        stopDragWait()
        landingEnd.cancel()
        letGo = nil
        tip = nil
        if let corner { lift.origin = corner }
        change(.move) {
            gesture = .move(drag)
            if landing == drag.id { landing = nil }
            carry = next
            hub.session.lift(drag.origin == .panel ? nil : drag.id)
            also()
        }
    }

    func bring(to corner: CGPoint, isOverPanel isOver: Bool, isScaled: Bool) {
        guard let held = carry else { return }
        if lift.origin != corner { lift.origin = corner }
        let scale = isScaled ? hub.scale : held.awayScale
        guard held.isOverPanel != isOver || held.scale != scale else { return }
        change(.move) {
            carry?.isOverPanel = isOver
            carry?.scale = scale
        }
    }

    func follow(_ target: PanelCell?, of drag: SpotDrag) {
        guard target != drag.cell else { return stopDragWait() }
        guard let target else {
            stopDragWait()
            return land(at: nil)
        }
        guard target != dragLanding?.cell else { return }
        stopDragWait()
        guard dragRest > .zero else { return land(at: target) }
        let delay = Delay()
        dragLanding = (target, delay)
        delay.after(dragRest, leeway: .zero) { [weak self] in
            self?.dragLanding = nil
            self?.land(at: target)
        }
    }

    private func endHideDrop() {
        guard hub.session.showsHideDrop else { return }
        change(.fade) { hub.session.showsHideDrop = false }
    }

    public var isOverHideDrop: Bool {
        hub.session.showsHideDrop && carry?.isOverHideDrop == true
    }

    public func dropSpot(by translation: CGSize) {
        asOnePress {
            letGo = nil
            guard let drag else { return }
            drop(drag, at: drag.holds(movedBy: translation) ? drag.cell(movedBy: drag.capped(translation, within: windowInPanel)) : nil)
        }
    }

    func drop(_ drag: SpotDrag, at cell: PanelCell?) {
        endHideDrop()
        stopDragWait()
        guard let cell else {
            guard drag.origin == .panel, carry?.isOverHideDrop == true, let entry = visible.first(where: { $0.id == drag.id }), entry.canLeavePanel else { return putBack(drag) }
            pointerMove = nil
            gesture = nil
            if landing != nil { landing = nil }
            return takeOffPanel(entry.id)
        }
        guard let landed = drag.moved(to: cell), let placement = landed.placement else { return putBack(drag) }
        let settle: () -> Void = { [self] in
            gesture = nil
            startLanding(of: drag.id)
            hub.session.lift(nil)
            rest(overPanelAt: placement)
        }
        let ended: @MainActor () -> Void = { self.endLanding(of: drag.id) }
        pointerMove = nil
        switch drag.origin {
        case .store:
            guard let card = carry else { return }
            change(.move, {
                hub.session.arrivals.append(SpotArrival(card: card, placement: placement))
                settle()
                updateVisible()
            }, completion: ended)
            install(drag.id, at: cell)
        case _ where drag.isGuest:
            guard case .placed = place(drag.id, at: cell, ending: settle, landed: ended) else { return putBack(drag) }
        case .panel, .list:
            guard cell != drag.home else { return putBack(drag, onPanel: true) }
            saveLayout(landed.layout, as: .move, selecting: drag.id, ending: settle, landed: ended)
        }
    }

    public func cancelDrag() {
        guard let drag else { return }
        letGo = drag.id
        endHideDrop()
        stopDragWait()
        putBack(drag)
    }

    private func putBack(_ drag: SpotDrag, onPanel: Bool = false) {
        pointerMove = nil
        change(.move, {
            gesture = nil
            startLanding(of: drag.id)
            updateVisible()
            if !drag.isGuest { selection = .card(drag.index) }
            if var held = carry, drag.origin != .panel, !onPanel {
                held.goHome(to: held.source.flatMap { place(of: $0, id: drag.id) })
                lift.origin = held.home
                carry = held
            } else {
                carryHome()
            }
        }, completion: { self.endLanding(of: drag.id) })
    }

    func carryHome() {
        guard let id = carry?.entry.id, let home = placement(of: id) else { return }
        rest(overPanelAt: home)
    }

    private func rest(overPanelAt placement: SpotPlacement) {
        lift.origin = inWindow(placement.rect.origin)
        guard isHubOpen, let held = carry else { return }
        if !held.isOverPanel { carry?.isOverPanel = true }
        if held.scale != hub.scale { carry?.scale = hub.scale }
    }

    func endArrival(of id: String) {
        guard hub.session.arrivals.contains(where: { $0.id == id }) else { return }
        change(.move) {
            hub.session.arrivals.removeAll { $0.id == id }
            updateVisible()
        }
    }

    func sendHome(arrival id: String) {
        guard isHubOpen, gesture == nil, carry == nil, let arrival = hub.session.arrivals.first(where: { $0.id == id }) else { return endArrival(of: id) }
        var held = arrival.card
        held.isOverPanel = true
        held.scale = hub.scale
        lift.origin = inWindow(arrival.placement.rect.origin)
        host.snap {
            carry = held
            landing = id
            hub.session.lift(id)
        }
        host.nextFrame { [weak self] in
            guard let self else { return }
            guard gesture == nil, carry?.entry.id == id else { return endArrival(of: id) }
            held.goHome(to: held.source.flatMap { self.place(of: $0, id: id) })
            change(.move, {
                hub.session.arrivals.removeAll { $0.id == id }
                lift.origin = held.home
                carry = held
                startLanding(of: id)
                updateVisible()
            }, completion: { self.endLanding(of: id) })
        }
    }

    private func startLanding(of id: String) {
        landing = id
        landingEnd.after(.seconds(host.length(of: .move)), leeway: .zero) { [weak self] in self?.endLanding(of: id) }
    }

    func endLanding(of id: String) {
        if landing == id { landing = nil }
        if gesture == nil, carry?.entry.id == id { carry = nil }
        if gesture == nil, hub.session.lifted == id { hub.session.lift(nil) }
        endQuickArranging()
    }

    private var windowInPanel: CGRect {
        let origin = panelOrigin()
        return windowInFrame.offsetBy(dx: -origin.x, dy: -origin.y)
    }

    private var windowInFrame: CGRect {
        SpotTokens.windowFrame.insetBy(dx: SpotTokens.padding, dy: SpotTokens.padding)
    }

    private func inWindow(_ point: CGPoint) -> CGPoint {
        let origin = panelOrigin()
        return CGPoint(x: point.x + origin.x, y: point.y + origin.y)
    }

    private func land(at target: PanelCell?) {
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
        if hub.session.showsHideDrop { hub.session.showsHideDrop = false }
        stopDragWait()
        pointerMove = nil
        if gesture != nil { gesture = nil }
        if carry != nil { carry = nil }
        if landing != nil { landing = nil }
        hub.session.lift(nil)
    }

    func stopDragWait() {
        dragLanding?.delay.cancel()
        dragLanding = nil
    }
}
