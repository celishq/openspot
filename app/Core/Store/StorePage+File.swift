import Foundation

extension StorePage {
    public init(reading url: URL, stagedIn place: URL, now: Date = Date()) throws {
        var package = try SpotPackage(contentsOf: url)
        if url.hasDirectoryPath, (try? package.checkedProof()) == nil { package.proof = nil }
        let review = try ReviewSpot(spot: package, folder: ReviewSpot.noFolder, namesMissing: false)
        try package.add(to: place)
        let chops = Proofs(url: place.appendingPathComponent(StoreSource.chopsName, isDirectory: true))
        if let proof = package.proof { chops.keepChops(of: proof) { package.blobs[$0] } }
        guard let spot = try SpotsFolder(url: place).scan().spots.first else { throw SpotError.fault("This file holds no spot.") }
        let readme = Readme(Readme.read(at: Readme.url(beside: spot.url)), in: spot.folder)
        let authors = package.proof?.authors().map { $0.with(ChopFolder(url: chops.chop(of: $0.account)).read(), isConfirmed: false) } ?? []
        let history = package.proof?.history(of: authors, now: now) ?? .unsigned
        let files = StoreFile.read(package.files.map(\.path), in: place)
        self.init(
            id: spot.id, spot: spot, from: "", readme: readme, shown: readme.blocks(under: spot.name), trust: review.lines, sentences: review.sentences,
            copy: .missing, samples: SpotSamples.read(of: spot, drawsViews: false), files: files, history: history,
            facts: StoreFacts(history: history, date: package.proof.map { SpotRevision(date: Date(timeIntervalSince1970: TimeInterval($0.last.event.createdAt)), hash: "").day(now: now) }, files: files, trust: review.lines), signer: authors.first?.name, isFile: true, link: nil
        )
    }
}
