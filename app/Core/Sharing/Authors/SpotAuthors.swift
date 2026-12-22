import Foundation

struct SpotAuthors: Sendable {
    let title: String
    let listed: [(name: String, account: String)]
    private let id: String
    private let folder: URL
    private let proof: SpotProof?
    private let mine: String?
    private let places: AppPlaces

    init(of name: String, from place: URL, in places: AppPlaces) throws {
        let isPath = name.contains("/")
        guard let folder = isPath ? URL(typed: name, in: place) : places.spots.readFolder(of: name), Manifest(folder: folder).isWritten else {
            throw SpotError.failed(1, "Openspot has no spot \(name). Run `openspot spot list` to see each one.")
        }
        let manifest = Manifest(folder: folder)
        if let fault = manifest.fault { throw SpotError.failed(1, fault) }
        id = isPath ? "" : name
        title = manifest.title ?? folder.deletingPathExtension().lastPathComponent
        listed = manifest.authors.sorted { $0.key < $1.key }.map { (name: $0.key, account: $0.value) }
        proof = SpotLineage(of: folder, in: places.proofs).readSigned()
        mine = try places.account.record()?.account
        self.folder = folder
        self.places = places
    }

    func isSigned(_ account: String) -> Bool {
        proof?.named.contains(account) ?? false
    }

    func editable() throws -> SpotAuthors {
        if places.spots.runsFromCore(id: id) { throw SpotError.failed(1, SpotsFolder.uneditable(id)) }
        if let proof, proof.accepts(mine), proof.owner.id != mine {
            throw SpotError.failed(1, "Only \(proof.author.name), who owns \(title), changes its authors.")
        }
        return self
    }

    func find(_ who: String) async throws -> Author {
        let author = AccountChain.isID(who) ? await named(who) : try await holder(of: who)
        if author.account == mine { throw SpotError.failed(1, "\(author.name) is your account, so it can publish \(title) already.") }
        if listed.contains(where: { $0.account == author.account }) { throw SpotError.failed(1, "\(author.name) is an author of \(title) already.") }
        return author
    }

    func add(_ author: Author) throws {
        let handle = author.handle.flatMap { AccountHandle($0)?.name } ?? author.suffix
        let name = listed.contains { $0.name == handle } ? "\(handle)-\(author.suffix)" : handle
        try Manifest.add(author: author.account, named: name, in: folder)
    }

    func remove(_ who: String) throws -> String {
        let name = Self.bare(who)
        guard let author = listed.first(where: { $0.account == who || $0.name == name || $0.name == AccountHandle(name)?.name }) else {
            throw SpotError.failed(1, "\(title) has no author \(who). Run `openspot author list` to see each one.")
        }
        try Manifest.remove(author: author.account, in: folder)
        return author.name
    }

    private func named(_ account: String) async -> Author {
        for registry in places.readRegistries() {
            if case .entry(let handle, let chain?) = await registry.entry(ofAccount: account), chain.id == account { return Author(account: account, handle: handle, chop: .plain, isConfirmed: true) }
        }
        return Author(account: account, handle: nil, chop: .plain)
    }

    private func holder(of who: String) async throws -> Author {
        let registries = places.readRegistries()
        guard let handle = AccountHandle(Self.bare(who), domain: registries.first?.domain) else { throw SpotError.failed(2, "Give a handle, such as @alice, or an account ID. \(AccountHandle.rule)") }
        guard let registry = registries.first(where: { $0.domain == handle.domain }) else {
            throw SpotError.failed(1, "Openspot doesn't ask \(handle.domain ?? "that registry") for handles. Add it in Settings › Developer › Handle registries, or give the account ID.")
        }
        switch await registry.entry(named: handle.name) {
        case .entry(let found, let chain?) where found == handle.text:
            return Author(account: try places.knownChains.newest(chain).id, handle: found, chop: .plain, isConfirmed: true)
        case .unreachable:
            throw SpotError.failed(1, "\(registry.domain) doesn't answer now. Try again later, or give the account ID.")
        default:
            throw SpotError.failed(1, "No account holds the handle \(handle.text).")
        }
    }

    private static func bare(_ who: String) -> String {
        who.hasPrefix("@") ? String(who.dropFirst()) : who
    }
}
