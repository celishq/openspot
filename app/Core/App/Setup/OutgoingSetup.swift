import Foundation
import Synchronization

struct OutgoingSetup: Sendable {
    struct Item: Equatable, Sendable {
        let id: String
        let scripts: [Spot]

        var spot: Spot {
            scripts[0]
        }

        func holds(_ spot: String) -> Bool {
            id == spot || scripts.contains { $0.id == spot }
        }

        func calls(_ other: Item) -> Bool {
            scripts.flatMap(\.bindings).contains { binding in other.scripts.contains { $0.id == binding.spot } }
        }
    }

    let name: String
    let config: Config
    let items: [Item]
    let places: AppPlaces
    let themes: ThemeFolder

    init(_ name: String, without left: [String], in places: AppPlaces, themes: ThemeFolder) throws {
        let setups = SetupFolder(places: places)
        let scan = setups.scan()
        let found = scan.find(name)
        let isInUse = found?.isInUse ?? (scan.items.isEmpty && name.caseInsensitiveCompare(SetupFolder.firstName) == .orderedSame)
        let part = isInUse ? places.config.read().setupPart : try setups.read(name)
        let own = try places.spots.scanOwn().files.filter { !$0.spots.isEmpty }.map { Item(id: $0.id, scripts: $0.spots) }
        for id in left where !own.contains(where: { $0.holds(id) }) {
            throw SpotError.failed(1, "The setup \(name) sends no spot \(id). Run `openspot setup share \(name) --dry-run` to see each one.")
        }
        let offered = own.filter { !left.contains(where: $0.holds) }
        var sent = offered.filter { item in
            (isInUse || item.scripts.contains { part.arrangement.names($0.id) }) && item.scripts.contains(where: part.isOn)
        }
        sent += sent.reaching { item in offered.filter(item.calls) }
        items = sent.sorted { $0.spot.name.localizedStandardCompare($1.spot.name) == .orderedAscending }
        let unsent = Set(own.filter { !sent.contains($0) }.flatMap(\.scripts).map(\.id))
        var config = part.sent
        config.forget { unsent.contains($0) }
        self.name = found?.name ?? SetupFolder.firstName
        self.config = config
        self.places = places
        self.themes = themes
    }

    func signed(by account: Account, views: ViewLibrary = .standard()) async throws -> SetupFile {
        let owner = try places.account.record()
        let unlocked = Mutex<AccountKey?>(nil)
        var packages: [SpotPackage] = []
        for item in items {
            do {
                let release = try await NextRelease(item.spot, in: places.spots, owner: owner?.account, places: places)
                let signed = try await release.signed(views: views) {
                    guard let owner else { return nil }
                    if let key = unlocked.withLock({ $0 }) { return (owner, key) }
                    guard let key = try await account.signing(to: "sign the spots of your setup") else { return nil }
                    unlocked.withLock { $0 = key }
                    return (owner, key)
                }
                guard let signed else { throw SpotError.fault("This Mac has no account to sign it. Share a spot once in the panel to make one.") }
                packages.append(signed.package)
            } catch {
                throw SpotError.failed(1, "Openspot cannot send \(item.spot.name). \((error as? SpotError)?.reason ?? error.localizedDescription)\nTo leave it out, add `--without \(item.id)`.")
            }
        }
        return try SetupFile(name: name, config: config, theme: try readTheme(), packages: packages)
    }

    private func readTheme() throws -> String? {
        guard let theme = config.theme, let found = themes.scan().find(theme), !found.isBuiltIn, let file = found.file else { return nil }
        return try String(contentsOf: file, encoding: .utf8)
    }
}
