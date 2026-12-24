import Foundation

extension SpotsModel {
    func takeDesktop() {
        let next = cards.filter { runs.desktop.contains($0.id) }.map { DesktopCard(id: $0.id, size: desktopSize(of: $0), place: arrangement.desktopPlace(of: $0.id), isInFront: arrangement.isDesktopFront(of: $0.id)) }
        guard next != desktopCards else { return }
        desktopCards = next
        host.showDesktop(next)
    }

    public func desktopShows(_ ids: Set<String>) {
        runs.desktopShows(ids)
    }

    public func moveDesktopCards(to places: [String: DesktopPlace], resizing resized: String? = nil, to size: SpotSize? = nil) {
        keepDesktop {
            for (id, place) in places { $0.set(desktopPlace: place, of: id) }
            if let resized, let size { $0.set(desktopSize: size, of: resized) }
        }
    }

    public func desktopSizes(of id: String) -> SizeChoice? {
        guard let entry = card(id: id) else { return nil }
        let start = desktopSize(of: entry)
        let sizes = sizes(of: entry)
        let rects = Dictionary(uniqueKeysWithValues: Set(sizes + [start]).map { ($0, SpotPlacement(index: 0, row: 0, column: 0, size: $0).rect) })
        return SizeChoice(id: id, start: start, rects: rects, order: sizes)
    }

    private func desktopSize(of entry: Entry) -> SpotSize {
        arrangement.desktopSize(of: entry.id).flatMap { sizes(of: entry).contains($0) ? $0 : nil } ?? entry.size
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
