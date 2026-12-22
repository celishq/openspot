import Foundation

extension ThemeShelf {
    public func newLevel() async {
        guard target.id != nil, follows, let skin else { return }
        change(skin)
        await save()
    }

    public func follow() async {
        guard let id = target.id else { return }
        await changeSurfaces { $0.set(nil, of: id) }
    }

    public func dropSizes(of spot: String) async {
        await changeSurfaces { surfaces in
            for id in surfaces.levels(of: spot).keys where id != spot { surfaces.set(nil, of: id) }
        }
    }

    func levels(of spot: String) -> [String: ThemeLevel] {
        surfaces?.levels(of: spot) ?? [:]
    }

    func restore(_ levels: [String: ThemeLevel], of spot: String) async {
        await changeSurfaces { surfaces in
            for id in surfaces.levels(of: spot).keys { surfaces.set(nil, of: id) }
            for (id, level) in levels { surfaces.set(level, of: id) }
        }
    }

    func changeSurfaces(_ work: (inout ThemeSurfaces) -> Void) async {
        await save()
        guard var next = surfaces else { return }
        let before = next
        work(&next)
        guard next != before else { return }
        edits += 1
        take(next)
        let (written, last) = (next, writes)
        let changed = before.own.union(next.own).filter { before.levels[$0] != next.levels[$0] }
        let isPanelNew = before.panel != next.panel
        writes = Task.detached {
            await last?.value
            if isPanelNew { try? written.write(.panel) }
            for id in changed { try? written.write(LookTarget(id)) }
        }
        await writes?.value
        if isPanelNew { wear(next.panel) }
        wearSpots(next.cards)
    }
}
