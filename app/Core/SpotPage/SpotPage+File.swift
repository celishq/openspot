import Foundation

extension SpotPage {
    public init(reading url: URL, stagedIn place: URL, now: Date = Date()) throws {
        var package = try SpotPackage(contentsOf: url)
        if url.hasDirectoryPath, (try? package.checkedProof()) == nil { package.proof = nil }
        try package.stage(in: place)
        let scan = try SpotsFolder(url: place).scan()
        let review = try ReviewSpot(spot: package, scan: scan, folder: nil)
        guard let spot = scan.spots.first else { throw SpotError.fault("This file holds no spot.") }
        let chops = StoreSource.chops(beside: spot.folder)
        let authors = package.proof?.authors().map { $0.with(ChopFolder(url: chops.chop(of: $0.account)).read(), isConfirmed: false) } ?? []
        self.init(
            id: spot.id, spot: spot, review: review, copy: .missing, history: package.proof?.history(of: authors, now: now) ?? .unsigned,
            revision: package.proof.map { SpotRevision(of: $0.last) }, now: now
        )
    }
}
