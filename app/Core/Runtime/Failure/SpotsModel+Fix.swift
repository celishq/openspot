import Foundation

extension SpotsModel {
    public func run(_ fix: Fix) {
        asOnePress {
            switch fix {
            case .url(let url):
                if let access = MacAccess(pane: url), openSettings(at: .accessOf(access)) { return }
                host.open(url)
            case .settings(let place): _ = openSettings(at: place)
            case .schedule(let id): runs.allowSchedule(of: id)
            case .join(let one, let other): runs.allowJoin(of: one, and: other)
            case .allow(let id, let use): Task { await settingsBook.allow(id, use: use) }
            case .unhide(let row): changeSearch(.unhide(row))
            case .failures(let id): showTimeline(about: id)
            case .turnOn(let ids): turnOn(ids)
            case .wait: break
            }
        }
    }

    func offer(_ needed: [Spot], of spot: String) {
        let names = ListFormatter.localizedString(byJoining: needed.map(\.name))
        let words = "\(entry(spot)?.spot.name ?? spot) needs \(names), which \(needed.count == 1 ? "is" : "are") off."
        toast(ToastNote(words: words, fix: .turnOn(needed.map(\.id))), of: spot)
    }

    private func turnOn(_ ids: [String]) {
        do {
            let next = try files.config.change { config in ids.forEach { config.set(setting: ReservedSetting.enabled, of: $0, to: "true") } }
            configChanged(.spots(ids), to: next)
        } catch {
            toast(.failure(SpotError.reason(of: error)))
        }
    }
}
