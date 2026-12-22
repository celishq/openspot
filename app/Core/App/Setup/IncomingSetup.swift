import Foundation

public struct IncomingSetup: Sendable {
    let file: SetupFile
    let spots: [IncomingSpot]
    let mine: [String: Spot]
    let defaults: SpotChoices
    let places: AppPlaces
    let themes: ThemeFolder

    @concurrent
    static func read(_ url: URL, in places: AppPlaces, themes: ThemeFolder) async throws -> IncomingSetup {
        let file = try SetupFile(contentsOf: url)
        if !file.parts.isEmpty { await places.refreshStores(now: RunClock().now()) }
        return IncomingSetup(file: file, places: places, themes: themes)
    }

    init(file: SetupFile, places: AppPlaces, themes: ThemeFolder) {
        self.file = file
        self.places = places
        self.themes = themes
        let stores = places.foundStores(in: places.config.read())
        let me = try? places.account.record()?.account
        mine = Dictionary(((try? places.spots.scan())?.spots ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        defaults = places.readDefaultConfig().arrangement
        spots = file.parts.map { IncomingSpot($0, me: me, stores: stores, places: places) }
    }

    var clashes: [IncomingSpot] {
        spots.filter { $0.new?.isClash == true }
    }

    var refused: [IncomingSpot] {
        spots.filter { if case .refused = $0.standing { true } else { false } }
    }

    func summary(asking command: String) -> String {
        let new = spots.compactMap { spot in spot.new.map { "\($0.review.summary)\(spot.words)\n" } }
        let cannot = refused.map { "\($0.name)\n\($0.words)\n" }
        return (["The setup \(file.name)\n"] + new + cannot + ["Openspot added nothing. Run `\(command) --yes` to add it."]).joined(separator: "\n")
    }

    @concurrent
    func add(_ clash: SpotClash?) async throws -> String {
        guard clash != nil || clashes.isEmpty else {
            throw SpotError.failed(1, "You have another spot named \(ListFormatter.localizedString(byJoining: clashes.map(\.name))). Add `--replace` to move yours to the Trash, or `--keep-both` to keep each.")
        }
        var config = file.config
        var added: [String] = []
        var faults = refused.map { "\($0.name): \($0.words)" }
        for spot in spots {
            do {
                guard let landed = try await spot.install(clash, in: places) else { continue }
                for (old, new) in landed where old != new { config.rename(spot: old, to: new) }
                added.append(spot.name)
            } catch {
                faults.append("\(spot.name): \((error as? SpotError)?.reason ?? error.localizedDescription)")
            }
        }
        if let theme = file.theme, let name = config.theme { config.set(theme: try themes.add(theme, as: name)) }
        let name = try SetupFolder(places: places).add(file.name, config)
        let spots = added.isEmpty ? "" : ", with \(ListFormatter.localizedString(byJoining: added))"
        return "Added the setup \(name)\(spots). To switch to it, run `openspot setup use '\(name)'`.\n" + faults.map { "Left out \($0)\n" }.joined()
    }
}
