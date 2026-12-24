import Foundation

extension SpotsModel {
    func takeDesktop() {
        let next = cards.filter { runs.desktop.contains($0.id) }.map { DesktopCard(id: $0.id, size: $0.size) }
        guard next != desktopCards else { return }
        desktopCards = next
        host.showDesktop(next)
    }

    public func desktopShows(_ ids: Set<String>) {
        runs.desktopShows(ids)
    }

    public func pressDesktopCard(_ id: String) {
        asOnePress {
            guard let entry = card(id: id), !openWaiting(entry) else { return }
            if entry.spot.mainAct == .sheet { return float(id) }
            run(entry)
        }
    }
}
