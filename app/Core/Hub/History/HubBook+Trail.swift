import Foundation

extension HubBook {
    @discardableResult
    func goBack() -> Bool {
        restore(trail.goBack(leaving: leave, where: lists))
    }

    @discardableResult
    func goForward() -> Bool {
        restore(trail.goForward(leaving: leave, where: lists))
    }

    func forgetTrail() {
        trail.start(at: stop)
        trail.settle(where: lists)
    }

    private var stop: HubStop {
        guard foundRow != nil, let pageItem else { return HubStop(tab: tab, picked: selection.picked, page: page) }
        return HubStop(tab: pageItem.own != nil ? .spots : .settings, picked: pageItem.id, page: page)
    }

    func leave() -> HubStop {
        endOpening()
        var left = trail.here ?? stop
        left.listOffset = foundRow == nil ? listOffset : nil
        return left
    }

    func record(from last: HubStop) {
        trail.record(stop, from: last)
        trail.settle(where: lists)
    }

    private func restore(_ next: HubStop?) -> Bool {
        guard let next else { return false }
        land(on: next.tab, picking: next.picked, start: next.listOffset.map(HubListStart.init(kept:)) ?? next.picked.map(HubListStart.row))
        if next.listOffset != nil { listOffset = next.listOffset }
        open(next.page)
        trail.land(at: next)
        trail.settle(where: lists)
        return true
    }
}
