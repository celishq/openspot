import Foundation

struct Publication: Sendable {
    let places: AppPlaces
    let account: Account
    var views = ViewLibrary.standard()

    func publish(_ id: String, at place: URL? = nil, to store: URL) async throws -> String {
        let folder = place.map { SpotsFolder(url: $0.deletingLastPathComponent()) } ?? places.spots
        let scan = try folder.scan()
        let found = place.map { place in scan.spots.first { $0.url.deletingLastPathComponent().standardizedFileURL == place.standardizedFileURL } }
            ?? scan.spots.first { $0.id == id }
        guard let spot = found else {
            throw SpotError.failed(1, "Openspot has no spot \(id). Run `openspot spot list` to see each one.")
        }
        guard let owner = try places.account.record() else {
            throw SpotError.failed(1, "This Mac has no account to sign \(spot.name). Share a spot once in the panel to make one.")
        }
        let release = try await NextRelease(spot, in: folder, owner: owner.account, places: places)
        let signing = account
        let signed = try await release.signed(views: views) { try await signing.signing().map { (owner, $0) } }
        guard let package = signed, let proof = package.proof else { throw SpotError.failed(1, "This Mac has no account to sign \(spot.name).") }
        try package.write(to: store)
        let root = package.roots.first ?? ""
        return "Published \(spot.name) Version \(proof.version), signed by \(proof.author.name), to \(store.appendingPathComponent(root).path).\n"
    }
}
