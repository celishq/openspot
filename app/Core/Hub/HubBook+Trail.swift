import Foundation

extension HubBook {
    @discardableResult
    func goBack() -> Bool {
        guard let next = Self.pop(&back, where: reaches) else { return false }
        forward.append(leave())
        restore(next)
        return true
    }

    @discardableResult
    func goForward() -> Bool {
        guard let next = Self.pop(&forward, where: reaches) else { return false }
        back.append(leave())
        restore(next)
        return true
    }

    func forgetTrail() {
        back = []
        forward = []
        here = stop
        takeTrail()
    }

    private var stop: HubStop {
        guard foundRow != nil, let pageItem else { return HubStop(tab: tab, picked: picked, page: page) }
        return HubStop(tab: pageItem.isYours ? .spots : .settings, picked: pageItem.id, page: page)
    }

    func leave() -> HubStop {
        endOpening()
        var left = here ?? stop
        left.listOffset = foundRow == nil ? listOffset : nil
        return left
    }

    func record(from last: HubStop) {
        let next = stop
        here = next
        guard !last.isSame(as: next) else { return }
        back.append(last)
        forward = []
        takeTrail()
    }

    private func restore(_ next: HubStop) {
        land(on: next.tab, picking: next.picked, start: next.listOffset.map(HubListStart.init(kept:)) ?? next.picked.map(HubListStart.row))
        if next.listOffset != nil { listOffset = next.listOffset }
        open(next.page)
        here = next
        takeTrail()
    }

    private static func pop(_ stops: inout [HubStop], where reaches: (HubStop) -> Bool) -> HubStop? {
        guard let place = stops.lastIndex(where: reaches) else { return nil }
        defer { stops.removeSubrange(place...) }
        return stops[place]
    }

    private func reaches(_ stop: HubStop) -> Bool {
        lists(stop.picked, in: stop.tab) && here?.isSame(as: stop) != true
    }

    func takeTrail() {
        let (goesBack, goesForward) = (back.contains(where: reaches), forward.contains(where: reaches))
        if canGoBack != goesBack { canGoBack = goesBack }
        if canGoForward != goesForward { canGoForward = goesForward }
    }
}
