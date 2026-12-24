import Foundation

extension SpotRuns {
    func desktopShows(_ ids: Set<String>) {
        let next = ids.intersection(desktop)
        guard next != desktopInSight else { return }
        let came = next.subtracting(desktopInSight)
        let left = desktopInSight.subtracting(next)
        desktopInSight = next
        for id in left { byID[id]?.leftDesktop() }
        for id in came {
            guard let run = byID[id] else { continue }
            if run.spot.triggers.showsOnPanel { run.show(event: .panel) }
            wanted.remove(id)
            want(id)
            run.settleScript()
        }
        updateClock()
    }
}
