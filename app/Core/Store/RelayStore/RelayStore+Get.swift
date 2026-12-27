import Foundation

extension RelayStore {
    func get(_ name: String, network: StoreNetwork, reuse: @escaping (String) -> Data? = { _ in nil }) async throws {
        do {
            try await fetch(name, network: network, reuse: reuse)
        } catch {
            throw ServerFault(error)
        }
    }

    private func fetch(_ name: String, network: StoreNetwork, reuse: @escaping (String) -> Data?) async throws {
        let place = folder.appendingPathComponent(name, isDirectory: true)
        guard let record = readRecord(), let listing = record.listings.first(where: { $0.folder == name }), Self.isCard(place), let proof = SpotProof(installedIn: place) else { return }
        let title = Manifest(folder: place).title ?? proof.last.spot
        let package = try await Self.package(of: proof, named: name, title: title, from: network.blobs(URL(string: record.blossom) ?? blossom), reuse: reuse)
        let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: folder, create: true)
        defer { try? FileManager.default.removeItem(at: work) }
        try package.write(to: work.appendingPathComponent("spot", isDirectory: true))
        try await FileLock(beside: folder, namesItself: true).hold {
            guard readRecord()?.listings.contains(listing) == true else {
                throw SpotError.fault("The Store changed its release of \(title), so Openspot took nothing. Try again.")
            }
            try work.appendingPathComponent("spot", isDirectory: true).appendingPathComponent(name, isDirectory: true).put(inPlaceOf: place)
        }
    }

    static func package(of proof: SpotProof, named name: String, title: String, from server: BlobServer, reuse: @escaping (String) -> Data? = { _ in nil }) async throws -> SpotPackage {
        let take = { (hash: String) async throws -> Data? in
            if let data = reuse(hash), FileHash.name(of: data) == hash { return data }
            return try await Self.blob(hash, from: server)
        }
        var found: [String: Data] = [:]
        for file in proof.last.files where found[file.hash] == nil {
            guard let data = try await take(file.hash) else {
                throw SpotError.fault("The store's Blossom server has no file \(file.path) of \(title), so Openspot took nothing.")
            }
            found[file.hash] = data
        }
        for hash in proof.hashes where found[hash] == nil {
            found[hash] = try? await take(hash)
        }
        for chop in proof.releases.compactMap(\.chop) {
            for hash in found[chop].flatMap(ChopFiles.init(json:))?.blobHashes ?? [] where found[hash] == nil {
                found[hash] = try? await take(hash)
            }
        }
        let files = proof.last.files.sorted { $0.path < $1.path }.map { file in
            SpotPackage.File(path: name + "/" + file.path, isExecutable: file.isExecutable, contents: found[file.hash] ?? Data())
        }
        let package = try SpotPackage(files: files).proving(proof) { found[$0] }
        _ = try package.checkedProof()
        return package
    }

    static func isCard(_ spot: URL) -> Bool {
        !FileManager.default.fileExists(atPath: spot.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName).path)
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
