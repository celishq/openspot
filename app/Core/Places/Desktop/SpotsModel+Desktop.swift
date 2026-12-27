import Foundation

extension SpotsModel {
    func takeDesktop() {
        let next = cards.filter { runs.desktop.contains($0.id) }.map { entry in
            let choice = arrangement.desktop(of: entry.id)
            return DesktopCard(id: entry.id, size: desktopSize(of: entry), place: choice.place, isInFront: choice.isInFront)
        }
        guard next != desktopCards else { return }
        desktopCards = next
        host.showDesktop(next)
    }

    public func desktopShows(_ ids: Set<String>) {
        runs.desktopShows(ids)
    }

    public func moveDesktopCards(to places: [String: DesktopPlace], resizing resized: String? = nil, to size: SpotSize? = nil) {
        asOnePress {
            do {
                try write(.spots) { config in
                    for (id, place) in places { config.arrangement.changeDesktop(of: id) { $0.place = place } }
                    if let resized, let size { config.arrangement.changeDesktop(of: resized) { $0.size = size } }
                }
                takeDesktop()
            } catch {
                toast(.failure("Openspot could not save the desktop. \(SpotError.reason(of: error))"))
            }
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
        arrangement.desktop(of: entry.id).size.flatMap { sizes(of: entry).contains($0) ? $0 : nil } ?? entry.size
    }

    public func touchDesktopCard(_ id: String) {
        asOnePress {
            guard newCards.contains(id) else { return }
            use(id)
            if newCards.isEmpty { seePanel() }
        }
    }

    public func pressDesktopCard(_ id: String) {
        asOnePress {
            guard let entry = card(id: id), !openWaiting(entry) else { return }
            if entry.spot.mainAct == .sheet { return float(id) }
            run(entry, in: .float)
        }
    }
}
