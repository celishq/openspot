import Foundation

extension HubBook {
    @discardableResult
    func goBack() -> Bool {
        guard let next = back.popLast() else { return false }
        forward.append(leave())
        restore(next)
        return true
    }

    @discardableResult
    func goForward() -> Bool {
        guard let next = forward.popLast() else { return false }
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
        return HubStop(tab: pageItem.own != nil ? .spots : .settings, picked: pageItem.id, page: page)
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

    private func takeTrail() {
        if canGoBack == back.isEmpty { canGoBack = !back.isEmpty }
        if canGoForward == forward.isEmpty { canGoForward = !forward.isEmpty }
    }
}
