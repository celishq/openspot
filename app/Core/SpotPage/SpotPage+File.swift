import Foundation

extension SpotPage {
    public init(reading url: URL, stagedIn place: URL, now: Date = Date()) throws {
        var package = try SpotPackage(contentsOf: url)
        if url.hasDirectoryPath, (try? package.checkedProof()) == nil { package.proof = nil }
        let review = try ReviewSpot(spot: package, folder: nil)
        try package.add(to: place)
        let chops = Proofs(url: place.appendingPathComponent(StoreSource.chopsName, isDirectory: true))
        if let proof = package.proof { chops.keepChops(of: proof) { package.blobs[$0] } }
        guard let spot = try SpotsFolder(url: place).scan().spots.first else { throw SpotError.fault("This file holds no spot.") }
        let authors = package.proof?.authors().map { $0.with(ChopFolder(url: chops.chop(of: $0.account)).read(), isConfirmed: false) } ?? []
        self.init(
            id: spot.id, spot: spot, review: review, copy: .missing, history: package.proof?.history(of: authors, now: now) ?? .unsigned,
            revision: package.proof.map { SpotRevision(of: $0.last) }, now: now
        )
    }
}
