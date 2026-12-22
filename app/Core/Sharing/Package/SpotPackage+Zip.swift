import Foundation

extension SpotPackage {
    private typealias Item = (names: [String], entry: ZipFile.Entry, contents: Data)

    init(opening zip: ZipFile, named name: String, isInside: Bool = false) throws {
        guard zip.entries.map(\.path).allSatisfy(Self.isSafe(entry:)) else { throw SpotError.fault("This file holds a path that leaves its folder, so Openspot does not open it.") }
        if let link = zip.entries.first(where: \.isLink) {
            throw SpotError.fault("This file holds a link, \((link.path as NSString).lastPathComponent), so Openspot does not open it.")
        }
        guard zip.size <= Self.sizeLimit else { throw Self.tooLarge(Self.sizeLimit) }
        let items: [Item] = try zip.entries.map { entry in
            try autoreleasepool { (entry.path.split(separator: "/").map(String.init).filter { $0 != "." }, entry, entry.isFolder ? Data() : try zip.contents(of: entry)) }
        }
        let loose = items.filter { $0.names.count == 1 && !$0.entry.isFolder && !$0.names[0].hasPrefix(".") }
        guard loose.allSatisfy({ Self.isSpot($0.names[0]) }) else {
            let root = "\(Self.name(of: loose, file: name)).\(Self.fileExtension)"
            try self.init(items.map { ([root] + $0.names, $0.entry, $0.contents) })
            return
        }
        let spots = Set(items.compactMap { item in Self.spotDepth(of: item.names).map { Array(item.names[...$0]) } })
        guard spots.count < 2 else { throw SpotError.fault("This file holds \(spots.count) spots. Openspot opens one spot at a time.") }
        guard let spot = spots.first else { throw SpotError.fault("This file holds no spot.") }
        if let file = items.first(where: { $0.names == spot && !$0.entry.isFolder }) {
            guard !isInside, let inner = try ZipFile(file.contents) else { throw SpotError.fault("This file is not a spot.") }
            try self.init(opening: inner, named: spot[spot.count - 1], isInside: true)
            return
        }
        try self.init(items.filter { $0.names.starts(with: spot) }.map { (Array($0.names.dropFirst(spot.count - 1)), $0.entry, $0.contents) })
    }

    private init(_ items: [Item]) throws {
        let files = items.filter { !$0.entry.isFolder }
        try self.init(
            files: files.filter { !$0.names.contains { $0.hasPrefix(".") } }
                .sorted { $0.names.lexicographicallyPrecedes($1.names) }
                .map { File(path: $0.names.joined(separator: "/"), isExecutable: $0.entry.isExecutable, contents: $0.contents) }
        )
        let kept = files.filter { $0.names.count > 2 && $0.names[1] == SpotProof.folder }
        proof = try kept.first { $0.names.dropFirst(2) == [SpotProof.fileName] }.flatMap { String(data: $0.contents, encoding: .utf8) }.map(SpotProof.init(text:))
        for file in kept where file.names.count == 4 && file.names[2] == SpotProof.blobsName && FileHash.hex(of: file.contents) == file.names[3] {
            blobs[FileHash.prefix + file.names[3]] = file.contents
        }
    }

    public func zip(to file: URL) throws {
        try zipped().write(to: file, options: .atomic)
    }

    func rooted(at new: String) throws -> SpotPackage {
        guard let old = roots.first, old != new else { return self }
        var package = try SpotPackage(files: files.map { File(path: new + $0.path.dropFirst(old.count), isExecutable: $0.isExecutable, contents: $0.contents) })
        package.proof = proof
        package.blobs = blobs
        return package
    }

    func zipped() throws -> Data {
        guard roots.count == 1, let root = roots.first else { throw SpotError.fault("A .spot file holds one spot.") }
        var all = files(in: root).map { File(path: String($0.path.dropFirst(root.count + 1)), isExecutable: $0.isExecutable, contents: $0.contents) }
        if let proof {
            all.append(File(path: "\(SpotProof.folder)/\(SpotProof.fileName)", isExecutable: false, contents: Data(proof.text.utf8)))
            all += blobs.sorted { $0.key < $1.key }.map { File(path: "\(SpotProof.folder)/\(SpotProof.blobsName)/\(FileHash.blobName(of: $0.key))", isExecutable: false, contents: $0.value) }
        }
        return try ZipFile.data(of: all)
    }

    public static func holdsSpot(_ paths: [String]) -> Bool {
        guard paths.count == 1, let path = paths.first, URL(fileURLWithPath: path).pathExtension.lowercased() == "zip",
              let zip = try? ZipFile(contentsOf: URL(fileURLWithPath: path))
        else { return false }
        return zip.entries.contains { spotDepth(of: $0.path.split(separator: "/").map(String.init)) != nil }
    }

    private static func isSpot(_ name: String) -> Bool {
        (name as NSString).pathExtension.lowercased() == fileExtension
    }

    private static func spotDepth(of names: [String]) -> Int? {
        names.firstIndex { !$0.hasPrefix(".") && isSpot($0) }
    }

    private static func name(of loose: [Item], file: String) -> String {
        let manifest = loose.first { $0.names == [Manifest.fileName] }.flatMap { String(data: $0.contents, encoding: .utf8) }
        if let main = Manifest(text: manifest, folder: "package.\(fileExtension)").main, loose.contains(where: { $0.names == [main] }) {
            return (main as NSString).deletingPathExtension
        }
        return (file as NSString).deletingPathExtension.replacingOccurrences(of: #"( \(\d+\)| copy( \d+)?)$"#, with: "", options: .regularExpression).lowercased()
    }

    static func isSafe(entry: String) -> Bool {
        !entry.hasPrefix("/") && !entry.split(separator: "/").contains("..")
    }
}
