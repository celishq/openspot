import Foundation

public struct SpotPackage: Equatable, Sendable {
    public struct File: Equatable, Sendable {
        public let path: String
        public let isExecutable: Bool
        public let contents: Data

        public init(path: String, isExecutable: Bool, contents: Data) {
            self.path = path
            self.isExecutable = isExecutable
            self.contents = contents
        }

        public var text: String? {
            guard let text = String(data: contents, encoding: .utf8), !contents.contains(0), Data(text.utf8) == contents else { return nil }
            return text
        }
    }

    public static let fileExtension = "spot"
    static let sizeLimit = 64_000_000
    static let shareLimit = 25_000_000
    private static let hiddenOrder: ClosedRange<UInt32> = 0x202A...0x202E
    private static let hiddenIsolate: ClosedRange<UInt32> = 0x2066...0x2069

    public let files: [File]
    public internal(set) var proof: SpotProof?
    public internal(set) var blobs: [String: Data] = [:]

    public init(files: [File]) throws {
        guard !files.isEmpty else { throw SpotError.fault("This file holds no files.") }
        var total = 0
        var taken = Set<String>()
        for file in files {
            guard Self.isSafe(path: file.path) else { throw SpotError.fault("Openspot cannot use the path \(file.path).") }
            guard Self.root(of: file.path) != nil else { throw SpotError.fault("\(file.path) is not in a .spot folder.") }
            if let text = file.text, Self.hidesOrder(text) { throw SpotError.fault("\(file.path) has hidden characters that change what the text shows.") }
            guard taken.insert(Self.folded(file.path)).inserted else { throw SpotError.fault("This file holds \(file.path) twice.") }
            total += file.contents.count
        }
        guard total <= Self.sizeLimit else { throw Self.tooLarge(Self.sizeLimit) }
        for file in files where Self.parents(of: file.path).contains(where: { taken.contains(Self.folded($0)) }) {
            throw SpotError.fault("This file holds \(file.path) twice.")
        }
        self.files = files
    }

    public init(contentsOf url: URL) throws {
        if Self.type(of: url) == .typeDirectory {
            var total = 0
            try self.init(files: try Self.files(at: url, path: url.lastPathComponent, total: &total, limit: Self.sizeLimit))
            proof = try Self.proof(in: url)
            blobs = Self.blobs(in: url)
            return
        }
        let head = (try? FileHandle(forReadingFrom: url)).flatMap { try? $0.read(upToCount: 4) }
        guard head == Data([0x50, 0x4B, 0x03, 0x04]) else { throw SpotError.fault("This file is not a spot.") }
        let names = try Self.run("/usr/bin/zipinfo", ["-1", url.path]).split(separator: "\n").map(String.init)
        guard names.allSatisfy(Self.isSafe(entry:)) else { throw SpotError.fault("This file holds a path that leaves its folder, so Openspot does not open it.") }
        let total = try Self.run("/usr/bin/zipinfo", ["-t", url.path]).components(separatedBy: " bytes uncompressed").first?
            .split(separator: " ").last.flatMap { Int($0) } ?? .max
        guard total <= Self.sizeLimit else { throw Self.tooLarge(Self.sizeLimit) }
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-open-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: place) }
        _ = try Self.run("/usr/bin/ditto", ["-x", "-k", url.path, place.path])
        for case let file as URL in FileManager.default.enumerator(at: place, includingPropertiesForKeys: [.isSymbolicLinkKey]) ?? FileManager.DirectoryEnumerator() {
            if try file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == true {
                throw SpotError.fault("This file holds a link, \(file.lastPathComponent), so Openspot does not open it.")
            }
        }
        let tops = try FileManager.default.contentsOfDirectory(atPath: place.path)
        let files = tops.filter { !$0.hasPrefix(".") && Self.type(of: place.appendingPathComponent($0)) != .typeDirectory }
        if files.allSatisfy({ ($0 as NSString).pathExtension.lowercased() == Self.fileExtension }) {
            let spots = Self.spots(in: place)
            guard spots.count < 2 else { throw SpotError.fault("This file holds \(spots.count) spots. Openspot opens one spot at a time.") }
            guard let spot = spots.first else { throw SpotError.fault("This file holds no spot.") }
            if Self.type(of: spot) == .typeDirectory {
                try self.init(paths: [spot.lastPathComponent], in: spot.deletingLastPathComponent())
            } else {
                try self.init(contentsOf: spot)
            }
            return
        }
        let root = "\(Self.name(of: files, in: place, file: url)).\(Self.fileExtension)"
        let spot = place.appendingPathComponent(".\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: false)
        for name in tops { try FileManager.default.moveItem(at: place.appendingPathComponent(name), to: spot.appendingPathComponent(name)) }
        try FileManager.default.moveItem(at: spot, to: place.appendingPathComponent(root))
        try self.init(paths: [root], in: place)
    }

    public init(sharing spot: Spot, from scan: ScanResult) throws {
        guard spot.host == nil, !spot.isBuiltIn else { throw SpotError.fault("\(spot.name) comes with Openspot, so it cannot be shared.") }
        guard let folder = Self.folder(of: spot, in: scan) else { throw SpotError.fault("This file holds no spot.") }
        var total = 0
        let files = try Self.files(at: folder, path: folder.lastPathComponent, total: &total, limit: Self.shareLimit, shares: true)
        let sources = files.filter { $0.path.hasSuffix(".\(SwiftProgram.sourceExtension)") }
        let programs = Set(sources.filter(\.isExecutable).map { Self.program(of: $0, in: files).path })
        try self.init(files: files.filter { file in
            if SwiftProgram.isProgram(URL(fileURLWithPath: file.path)) { return programs.contains(file.path) }
            return !ViewLibrary.isLibrary(file.path) || sources.contains { ViewLibrary.path(beside: $0.path, text: $0.contents) == file.path }
        })
    }

    init(paths: [String], in folder: URL) throws {
        var total = 0
        try self.init(files: try paths.flatMap { try Self.files(at: folder.appendingPathComponent($0), path: $0, total: &total, limit: Self.sizeLimit) })
        if roots.count == 1, let root = roots.first {
            proof = try Self.proof(in: folder.appendingPathComponent(root))
            blobs = Self.blobs(in: folder.appendingPathComponent(root))
        }
    }

    public var needsCompile: Bool {
        !uncompiled.isEmpty || !unbuiltViews.isEmpty
    }

    public func compiled(by program: SwiftProgram = SwiftProgram(), views: ViewLibrary = .standard()) async throws -> SpotPackage {
        var all = files
        for (file, path, more) in uncompiled {
            all.append(File(path: path, isExecutable: true, contents: try await program.build(source: file.contents, with: more)))
        }
        for (file, path) in unbuiltViews {
            let name = URL(fileURLWithPath: file.path).lastPathComponent
            all.append(File(path: path, isExecutable: false, contents: try await views.build(source: file.contents, named: name, kinds: SwiftBuild.kinds)))
        }
        return try SpotPackage(files: all)
    }

    private var uncompiled: [(file: File, path: String, more: [SwiftBuild.File])] {
        files.compactMap { file in
            guard file.isExecutable, file.path.hasSuffix(".\(SwiftProgram.sourceExtension)") else { return nil }
            let program = Self.program(of: file, in: files)
            return files.contains { $0.path == program.path } ? nil : (file, program.path, program.more)
        }
    }

    private static func program(of script: File, in files: [File]) -> (path: String, more: [SwiftBuild.File]) {
        let more = SwiftProgram.sources(of: script, in: files)
        return (SwiftProgram.path(beside: script.path, hash: SwiftProgram.name(of: script.contents, with: more)), more)
    }

    private var unbuiltViews: [(file: File, path: String)] {
        let roles = SpotFiles(package: self)
        return roles.scripts.flatMap(roles.views(of:)).compactMap { source in
            guard let file = files.first(where: { $0.path == source }) else { return nil }
            let path = ViewLibrary.path(beside: source, text: file.contents)
            return files.contains(where: { $0.path == path }) ? nil : (file, path)
        }
    }

    public var roots: [String] {
        files.compactMap { Self.root(of: $0.path) }.reduce(into: []) { roots, root in if !roots.contains(root) { roots.append(root) } }
    }

    public func files(in root: String) -> [File] {
        files.filter { $0.path.hasPrefix(root + "/") }
    }

    public var readme: String? {
        roots.first.flatMap { text(of: Readme.name, in: $0) }?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var sampleText: String? {
        roots.first.flatMap { root in
            let folder = "\(root)/\(SpotSample.folderName)/"
            let names = files.map(\.path).filter { $0.hasPrefix(folder) }.map { String($0.dropFirst(folder.count)) }
            return SpotSample.ordered(names).first.flatMap { text(of: SpotSample.folderName + "/" + $0, in: root) }
        }
    }

    func text(of name: String, in root: String) -> String? {
        files.first { $0.path == "\(root)/\(name)" }?.text
    }

    public func digest(of root: String) -> SpotDigest {
        SpotDigest(files(in: root))
    }

    public func write(to folder: URL) throws {
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let draft = folder.appendingPathComponent(".draft-\(UUID().uuidString)", isDirectory: true)
        defer { try? manager.removeItem(at: draft) }
        try add(to: draft)
        for root in roots {
            let url = folder.appendingPathComponent(root, isDirectory: true)
            if manager.fileExists(atPath: url.path) { try manager.removeItem(at: url) }
            try manager.moveItem(at: draft.appendingPathComponent(root), to: url)
        }
    }

    public func zip(to file: URL) throws {
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-zip-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: place) }
        try add(to: place)
        try? FileManager.default.removeItem(at: file)
        guard roots.count == 1, let root = roots.first else { throw SpotError.fault("A .spot file holds one spot.") }
        let spot = place.appendingPathComponent(root, isDirectory: true)
        _ = try Self.run("/usr/bin/ditto", ["-c", "-k", "--sequesterRsrc", spot.path, file.path])
    }

    public static func holdsSpot(_ paths: [String]) -> Bool {
        guard paths.count == 1, let path = paths.first, URL(fileURLWithPath: path).pathExtension.lowercased() == "zip",
              let names = try? run("/usr/bin/zipinfo", ["-1", path])
        else { return false }
        return names.split(separator: "\n").contains { spotDepth(of: $0.split(separator: "/").map(String.init)) != nil }
    }

    private static func spotDepth(of names: [String]) -> Int? {
        guard names.first != "__MACOSX" else { return nil }
        return names.firstIndex { !$0.hasPrefix(".") && ($0 as NSString).pathExtension.lowercased() == fileExtension }
    }

    private static func spots(in folder: URL) -> [URL] {
        let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
        var spots: [URL] = []
        while let url = walk?.nextObject() as? URL {
            let names = Array(url.pathComponents.dropFirst(folder.pathComponents.count))
            guard let depth = spotDepth(of: names) else { continue }
            if depth == names.count - 1 { spots.append(url) }
            walk?.skipDescendants()
        }
        return spots
    }

    private static func name(of tops: [String], in place: URL, file: URL) -> String {
        let manifest = try? String(contentsOf: place.appendingPathComponent(Manifest.fileName), encoding: .utf8)
        if let main = Manifest(text: manifest, folder: "package.\(fileExtension)").mainFile, tops.contains(main) {
            return (main as NSString).deletingPathExtension
        }
        let others: Set<String> = ["spot", "readme", "sample"]
        let data: Set<String> = ["md", "toml", "frame", "json", "jsonl", "txt", "png", "jpg", "jpeg", "gif", "svg", "mp4", "mov", "program", "view"]
        let stems = Set(tops.filter { !$0.hasPrefix(".") }.map { $0 as NSString }
            .filter { !data.contains($0.pathExtension.lowercased()) && !others.contains($0.deletingPathExtension) }
            .map { $0.deletingPathExtension })
        return stems.count == 1 ? stems.first ?? "" : uncopied(file.deletingPathExtension().lastPathComponent).lowercased()
    }

    private static func uncopied(_ name: String) -> String {
        name.replacingOccurrences(of: #"( \(\d+\)| copy( \d+)?| \d+)$"#, with: "", options: .regularExpression)
    }

    private static func blobs(in folder: URL) -> [String: Data] {
        let place = folder.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: place.path)) ?? []
        var blobs: [String: Data] = [:]
        for name in names {
            guard let data = try? Data(contentsOf: place.appendingPathComponent(name)), BLAKE3.name(of: data) == name else { continue }
            blobs[name] = data
        }
        return blobs
    }

    private func addProof(to folder: URL) throws {
        guard roots.count == 1, let root = roots.first, let proof else { return }
        let place = folder.appendingPathComponent(root).appendingPathComponent(SpotProof.folder, isDirectory: true)
        try FileManager.default.createDirectory(at: place.appendingPathComponent(SpotProof.blobsName), withIntermediateDirectories: true)
        try Data(proof.text.utf8).write(to: place.appendingPathComponent(SpotProof.fileName), options: .atomic)
        for (name, data) in blobs { try data.write(to: place.appendingPathComponent(SpotProof.blobsName).appendingPathComponent(name), options: .atomic) }
    }

    private static func proof(in folder: URL) throws -> SpotProof? {
        try (try? String(contentsOf: folder.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.fileName), encoding: .utf8)).map(SpotProof.init(text:))
    }

    static func isSafe(entry: String) -> Bool {
        !entry.hasPrefix("/") && !entry.split(separator: "/").contains("..")
    }

    private static func root(of path: String) -> String? {
        let names = path.split(separator: "/")
        guard names.count > 1, let first = names.first, (first as NSString).pathExtension.lowercased() == fileExtension else { return nil }
        return String(first)
    }

    private static func run(_ tool: String, _ arguments: [String]) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        guard process.terminationStatus == 0 else { throw SpotError.fault("Openspot cannot read this file. \(text)") }
        return text
    }

    public static func fileName(for name: String) -> String {
        let words = name.split { $0 == "/" || $0 == ":" || $0.isNewline || $0.unicodeScalars.contains(where: { $0.value < 0x20 }) }
            .map { String($0.drop { $0 == "." }) }
            .filter { !$0.isEmpty }
        return "\(words.isEmpty ? "Spot" : words.joined(separator: "-")).\(fileExtension)"
    }

    public static func isFile(_ paths: [String]) -> Bool {
        !paths.isEmpty && paths.allSatisfy { URL(fileURLWithPath: $0).pathExtension.lowercased() == fileExtension }
    }

    public static func file(in text: String) -> URL? {
        var path = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.count > 1, let quote = path.first, quote == "'" || quote == "\"", path.last == quote { path = String(path.dropFirst().dropLast()) }
        if path.hasPrefix("file://") {
            path = URL(string: path)?.path ?? path
        } else {
            path = path.replacingOccurrences(of: "\\ ", with: " ")
        }
        guard path.hasPrefix("/"), isFile([path]), FileManager.default.fileExists(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    public func notice(name: String) -> String {
        files.count == 1
            ? "\(name) copied. Check it for secrets before you send it."
            : "\(name) copied, with \(files.count) files. Check them for secrets before you send them."
    }

    func clash(in folder: URL) -> String? {
        for file in files {
            var place = folder
            let names = file.path.split(separator: "/").map(String.init)
            for name in names.dropLast() {
                place.appendPathComponent(name)
                guard let type = Self.type(of: place) else { break }
                if type != .typeDirectory { return "\(file.path) cannot go into the spots folder, because \(name) is not a folder." }
            }
            if Self.type(of: folder.appendingPathComponent(file.path)) == .typeDirectory {
                return "\(file.path) cannot replace a folder of the same name."
            }
        }
        return nil
    }

    func replaced(in folder: URL) -> [String] {
        files.filter { file in
            let url = folder.appendingPathComponent(file.path)
            guard FileManager.default.fileExists(atPath: url.path) else { return false }
            return (try? Data(contentsOf: url)) != file.contents || FileManager.default.isExecutableFile(atPath: url.path) != file.isExecutable
        }.map(\.path)
    }

    public func add(to folder: URL, discard: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }) throws {
        if let clash = clash(in: folder) { throw SpotError.fault(clash) }
        let replaced = replaced(in: folder)
        for file in files {
            let url = folder.appendingPathComponent(file.path)
            let isNew = !FileManager.default.fileExists(atPath: url.path)
            guard isNew || replaced.contains(file.path) else { continue }
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if !isNew { try discard(url) }
            try file.contents.write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: file.isExecutable ? 0o755 : 0o644], ofItemAtPath: url.path)
        }
        try addProof(to: folder)
    }

    private static func tooLarge(_ limit: Int) -> SpotError {
        .fault("This spot is over the \(limit / 1_000_000) MB limit.")
    }

    private static func folder(of spot: Spot, in scan: ScanResult) -> URL? {
        guard let file = scan.files.first(where: { $0.spots.contains { $0.id == spot.id } }),
              let first = file.spots.first, first.host == nil, !first.isBuiltIn
        else { return nil }
        return first.url.deletingLastPathComponent()
    }

    static let testsFolder = "tests"

    private static func isTests(_ path: String) -> Bool {
        let parts = path.split(separator: "/")
        return parts.count == 2 && parts[1] == testsFolder
    }

    private static func files(at url: URL, path: String, total: inout Int, limit: Int, shares: Bool = false) throws -> [File] {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) else { return [] }
        if isFolder.boolValue {
            if shares, isTests(path) { return [] }
            if path.contains("/"), type(of: url) == .typeSymbolicLink { return [] }
            let names = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
                .map(\.lastPathComponent)
                .sorted()
            return try names.flatMap { try files(at: url.appendingPathComponent($0), path: "\(path)/\($0)", total: &total, limit: limit, shares: shares) }
        }
        total += (try FileManager.default.attributesOfItem(atPath: url.resolvingSymlinksInPath().path)[.size] as? Int) ?? 0
        guard total <= limit else { throw tooLarge(limit) }
        return [File(path: path, isExecutable: FileManager.default.isExecutableFile(atPath: url.path), contents: try Data(contentsOf: url))]
    }

    private static func type(of url: URL) -> FileAttributeType? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType
    }

    private static func isSafe(path: String) -> Bool {
        let names = path.split(separator: "/", omittingEmptySubsequences: false)
        return !path.isEmpty && names.allSatisfy { name in
            !name.isEmpty && !name.hasPrefix(".") && !name.unicodeScalars.contains { $0.value < 0x20 || $0.value == 0x7F } && !hidesOrder(String(name))
        }
    }

    private static func hidesOrder(_ text: String) -> Bool {
        text.unicodeScalars.contains { hiddenOrder.contains($0.value) || hiddenIsolate.contains($0.value) }
    }

    private static func folded(_ path: String) -> String {
        path.precomposedStringWithCanonicalMapping.lowercased()
    }

    private static func parents(of path: String) -> [String] {
        let names = path.split(separator: "/").map(String.init)
        return names.indices.dropLast().map { names[...$0].joined(separator: "/") }
    }
}
