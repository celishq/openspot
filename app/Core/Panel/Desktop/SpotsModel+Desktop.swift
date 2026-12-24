import Foundation

extension SpotsModel {
    func takeDesktop() {
        let next = cards.filter { runs.desktop.contains($0.id) }.map { DesktopCard(id: $0.id, size: $0.size, place: arrangement.desktopPlace(of: $0.id), isInFront: arrangement.isDesktopFront(of: $0.id)) }
        guard next != desktopCards else { return }
        desktopCards = next
        host.showDesktop(next)
    }

    public func desktopShows(_ ids: Set<String>) {
        runs.desktopShows(ids)
    }

    public func moveDesktopCards(to places: [String: DesktopPlace]) {
        keepDesktop { for (id, place) in places { $0.set(desktopPlace: place, of: id) } }
    }

    public func bringDesktopCard(_ id: String, toFront isInFront: Bool) {
        keepDesktop { $0.set(isDesktopFront: isInFront, of: id) }
    }

    private func keepDesktop(_ edit: (inout SpotChoices) -> Void) {
        asOnePress {
            do {
                try write(.spots) { edit(&$0.arrangement) }
                takeDesktop()
            } catch {
                toast(.failure("Openspot could not save the desktop. \(Self.reason(error))"))
            }
        }
    }

    public func pressDesktopCard(_ id: String) {
        asOnePress {
            guard let entry = card(id: id), !openWaiting(entry) else { return }
            if entry.spot.mainAct == .sheet { return float(id) }
            run(entry)
        }
    }
}
