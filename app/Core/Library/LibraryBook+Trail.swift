import Foundation

extension LibraryBook {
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

    private var stop: LibraryStop {
        LibraryStop(tab: tab, picked: picked, page: settingsPage)
    }

    func leave() -> LibraryStop {
        var left = here ?? stop
        left.listOffset = listOffset
        return left
    }

    func record(from last: LibraryStop) {
        let next = stop
        here = next
        guard !last.isSame(as: next) else { return }
        back.append(last)
        forward = []
        takeTrail()
    }

    private func restore(_ next: LibraryStop) {
        land(on: next.tab, picking: next.picked, start: next.listOffset.map(LibraryListStart.init(kept:)) ?? next.picked.map(LibraryListStart.row))
        if next.listOffset != nil { listOffset = next.listOffset }
        subpage = next.page.flatMap { page in next.picked.map { ($0, page) } }
        isPickStale = true
        here = next
        takeTrail()
    }

    private func takeTrail() {
        if canGoBack == back.isEmpty { canGoBack = !back.isEmpty }
        if canGoForward == forward.isEmpty { canGoForward = !forward.isEmpty }
    }
}
