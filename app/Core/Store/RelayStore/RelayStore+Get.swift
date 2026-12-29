import Foundation

extension RelayStore {
    static let readsAtOnce = 8

    func get(_ name: String, network: StoreNetwork, reuse: @escaping (String) -> Data? = { _ in nil }) async throws {
        try await getNewest(name, network: network, reuse: reuse)
        try await getEarlier(name, network: network, reuse: reuse)
    }

    @discardableResult
    func getNewest(_ name: String, network: StoreNetwork, reuse: @escaping (String) -> Data? = { _ in nil }) async throws -> Bool {
        do {
            return try await fetchNewest(name, network: network, reuse: reuse)
        } catch {
            throw ServerFault(error)
        }
    }

    func getEarlier(_ name: String, network: StoreNetwork, reuse: @escaping (String) -> Data? = { _ in nil }) async throws {
        do {
            try await fetchEarlier(name, network: network, reuse: reuse)
        } catch {
            throw ServerFault(error)
        }
    }

    private func fetchNewest(_ name: String, network: StoreNetwork, reuse: @escaping (String) -> Data?) async throws -> Bool {
        let place = folder.appendingPathComponent(name, isDirectory: true)
        guard let record = readRecord(), let listing = record.listings.first(where: { $0.folder == name }), Self.isCard(place), let proof = SpotProof(installedIn: place) else { return false }
        let title = Manifest(folder: place).title ?? proof.last.spot
        let package = try await Self.newest(of: proof, named: name, title: title, from: network.blobs(URL(string: record.blossom) ?? blossom), reuse: reuse).proving(proof)
        _ = try package.checkedProof()
        let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
        defer { try? FileManager.default.removeItem(at: work) }
        try package.write(to: work.appendingPathComponent("spot", isDirectory: true))
        try await FileLock(beside: folder, namesItself: true).hold {
            guard readRecord()?.listings.contains(listing) == true else {
                throw Self.changed(title)
            }
            guard Self.isCard(place) else { return }
            try work.appendingPathComponent("spot", isDirectory: true).appendingPathComponent(name, isDirectory: true).put(inPlaceOf: place)
        }
        return true
    }

    private func fetchEarlier(_ name: String, network: StoreNetwork, reuse: @escaping (String) -> Data?) async throws {
        let place = folder.appendingPathComponent(name, isDirectory: true)
        guard let record = readRecord(), let listing = record.listings.first(where: { $0.folder == name }), let proof = SpotProof(installedIn: place) else { return }
        let title = Manifest(folder: place).title ?? proof.last.spot
        guard !Self.isCard(place) else { throw Self.changed(title) }
        let blobs = Self.blobs(of: place)
        let found = await Self.earlier(of: proof, from: network.blobs(URL(string: record.blossom) ?? blossom)) { FileHash.readBlob($0, in: blobs) ?? reuse($0) }
        let missing = found.filter { !FileManager.default.fileExists(atPath: blobs.appendingPathComponent(FileHash.blobName(of: $0.key)).path) }
        try await FileLock(beside: folder, namesItself: true).hold {
            guard readRecord()?.listings.contains(listing) == true, !Self.isCard(place) else { throw Self.changed(title) }
            for (hash, data) in missing { try data.write(to: blobs.appendingPathComponent(FileHash.blobName(of: hash)), options: .atomic) }
        }
    }

    private static func changed(_ title: String) -> SpotError {
        SpotError.fault("The Store changed its release of \(title), so Openspot took nothing. Try again.")
    }

    static func package(of proof: SpotProof, named name: String, title: String, from server: BlobServer) async throws -> SpotPackage {
        let newest = try await newest(of: proof, named: name, title: title, from: server) { _ in nil }
        let earlier = await earlier(of: proof, from: server) { _ in nil }
        let package = newest.proving(proof) { earlier[$0] }
        _ = try package.checkedProof()
        return package
    }

    private static func newest(of proof: SpotProof, named name: String, title: String, from server: BlobServer, reuse: (String) -> Data?) async throws -> SpotPackage {
        let found = try await take(Set(proof.last.files.map(\.hash)), reuse: reuse) { try await blob($0, from: server) }
        if let file = proof.last.files.first(where: { found[$0.hash] == nil }) {
            throw SpotError.fault("The store's Blossom server has no file \(file.path) of \(title), so Openspot took nothing.")
        }
        return try SpotPackage(files: proof.last.files.sorted { $0.path < $1.path }.map { file in
            SpotPackage.File(path: name + "/" + file.path, isExecutable: file.isExecutable, contents: found[file.hash] ?? Data())
        })
    }

    private static func earlier(of proof: SpotProof, from server: BlobServer, reuse: (String) -> Data?) async -> [String: Data] {
        let ask = { @Sendable (hash: String) async -> Data? in try? await blob(hash, from: server) }
        let hashes = proof.hashes.subtracting(proof.last.files.map(\.hash))
        let found = (try? await take(hashes, reuse: reuse, ask)) ?? [:]
        let chops = Set(proof.releases.compactMap(\.chop).flatMap { found[$0].flatMap(ChopFiles.init(json:))?.blobHashes ?? [] })
        let pictures = (try? await take(chops.subtracting(found.keys), reuse: reuse, ask)) ?? [:]
        return found.merging(pictures) { first, _ in first }
    }

    private static func take(_ hashes: Set<String>, reuse: (String) -> Data?, _ ask: @escaping @Sendable (String) async throws -> Data?) async throws -> [String: Data] {
        var found: [String: Data] = [:]
        for hash in hashes {
            if let data = reuse(hash), FileHash.name(of: data) == hash { found[hash] = data }
        }
        var due = hashes.subtracting(found.keys).sorted()[...]
        try await withThrowingTaskGroup(of: (String, Data?).self) { group in
            for hash in due.prefix(readsAtOnce) { group.addTask { (hash, try await ask(hash)) } }
            due = due.dropFirst(readsAtOnce)
            while let (hash, data) = try await group.next() {
                found[hash] = data
                if let next = due.popFirst() { group.addTask { (next, try await ask(next)) } }
            }
        }
        return found
    }

    private static func blobs(of spot: URL) -> URL {
        spot.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName, isDirectory: true)
    }

    static func isCard(_ spot: URL) -> Bool {
        !FileManager.default.fileExists(atPath: blobs(of: spot).path)
    }

    static func blob(_ hash: String, from server: BlobServer) async throws -> Data? {
        let hex = FileHash.blobName(of: hash)
        guard let data = try await server.blob(hex) else { return nil }
        guard FileHash.name(of: data) == hash else {
            throw SpotError.fault("The store's Blossom server gave a file whose sha256 is not \(hex), so Openspot took nothing.")
        }
        return data
    }
}
