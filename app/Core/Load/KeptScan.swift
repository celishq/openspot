import Foundation
import Synchronization

public final class KeptScan: Sendable {
    private struct Kept: Sendable {
        let states: [String: [Int]]
        let entries: [SpotLoad.Entry]
    }

    public static let shared = KeptScan()

    private let limit: Int
    private let kept = Mutex<[String: Kept]>([:])

    public init(limit: Int = 1024) {
        self.limit = limit
    }

    public func load(_ folder: SpotsFolder) -> SpotLoad {
        if folder.wrapsLooseFiles { try? SpotsFolder.wrap(folder.url) }
        var stamp: [String: [Int]] = [:]
        var entries: [SpotLoad.Entry] = []
        var loose: [ScanResult.Refusal] = []
        var visited: Set<String> = []
        let own = try? Self.sorted(in: folder.url)
        for file in own ?? [] {
            stamp[file.path] = Self.state(of: file.path)
            guard SpotsFolder.isLoose(file) else { continue }
            loose.append(ScanResult.Refusal(file: file.lastPathComponent, reason: SpotsFolder.looseReason(file, in: folder.url)))
        }
        let ownFolders = Self.spotFolders(in: own ?? [])
        let taken = ownFolders.filter { $0.lastPathComponent.lowercased() == SpotsFolder.appName }
        loose += taken.map { ScanResult.Refusal(file: $0.lastPathComponent, reason: SpotsFolder.appNameReason) }
        entries += read(ownFolders.filter { !taken.contains($0) }, origin: .own, into: &stamp, visiting: &visited)
        let core = folder.core.map { Self.spotFolders(in: (try? Self.sorted(in: $0)) ?? []) } ?? []
        let app = core.filter { $0.lastPathComponent == SpotsFolder.appName }
        entries += read(core.filter { !app.contains($0) }, origin: .core, into: &stamp, visiting: &visited)
        entries += read(app, origin: .app, into: &stamp, visiting: &visited)
        var sources: [String: [String]] = [:]
        for spot in entries.flatMap({ $0.spots ?? [] }) where !spot.sources.isEmpty {
            let folder = spot.url.deletingLastPathComponent()
            let paths = SwiftProgram.paths(named: spot.sources, beside: spot.url).map { folder.appendingPathComponent($0).path }
            for path in paths where stamp[path] == nil { stamp[path] = Self.state(of: path) }
            sources[spot.url.path] = paths
        }
        kept.withLock { kept in
            if kept.count > limit { kept = kept.filter { visited.contains($0.key) } }
        }
        let failure = own == nil && folder.core == nil ? "Openspot cannot read the folder \(folder.url.path)." : nil
        return SpotLoad(entries: entries, loose: loose, failure: failure, stamp: stamp, sources: sources)
    }

    private func read(_ folders: [URL], origin: SpotLoad.Origin, into stamp: inout [String: [Int]], visiting visited: inout Set<String>) -> [SpotLoad.Entry] {
        folders.flatMap { folder in
            var states = [folder.path: Self.state(of: folder.path)]
            let files = ((try? Self.sorted(in: folder)) ?? []).filter { file in
                let state = Self.state(of: file.path)
                states[file.path] = state
                return state.first != Int(S_IFDIR)
            }
            stamp.merge(states) { _, new in new }
            let key = "\(origin) \(folder.path)"
            visited.insert(key)
            if let kept = kept.withLock({ $0[key] }), kept.states == states { return kept.entries }
            let manifest = Manifest(folder: folder)
            if manifest.namesNoMain {
                let entries = manifest.state == SpotFile.draft ? [] : [SpotLoad.Entry(id: folder.deletingPathExtension().lastPathComponent, file: folder.appendingPathComponent(Manifest.fileName), origin: origin, spots: nil, refusal: Self.noMain(in: folder, files: files), added: nil, installed: nil)]
                kept.withLock { $0[key] = Kept(states: states, entries: entries) }
                return entries
            }
            let installed = origin == .own ? (try? folder.resourceValues(forKeys: [.addedToDirectoryDateKey]).addedToDirectoryDate) : nil
            let entries = files.filter { $0.lastPathComponent != Manifest.fileName }.map { Self.entry(of: $0, origin: origin, manifest: manifest, installed: installed) }
            kept.withLock { $0[key] = Kept(states: states, entries: entries) }
            return entries
        }
    }

    private static func entry(of file: URL, origin: SpotLoad.Origin, manifest: Manifest, installed: Date?) -> SpotLoad.Entry {
        let id = SpotID(file: file, manifest: manifest).description
        let added = origin == .own ? (try? file.resourceValues(forKeys: [.creationDateKey]).creationDate) : nil
        ScanWork.meter?.parse()
        do {
            let parsed = SpotLoad.Entry(id: id, file: file, origin: origin, spots: try SpotFile(file: file, id: id, manifest: manifest, isApp: origin == .app)?.spots, refusal: nil, added: added, installed: installed)
            return SpotLoad.Entry(id: id, file: file, origin: origin, spots: parsed.spots?.map(parsed.placed), refusal: nil, added: added, installed: installed)
        } catch {
            let reason = (error as? SpotError)?.reason ?? String(describing: error)
            return SpotLoad.Entry(id: id, file: file, origin: origin, spots: nil, refusal: reason, added: added, installed: installed)
        }
    }

    private static func noMain(in folder: URL, files: [URL]) -> String {
        let stem = folder.deletingPathExtension().lastPathComponent
        let programs = files.filter { $0.lastPathComponent != Manifest.fileName && (FileManager.default.isExecutableFile(atPath: $0.path) || $0.pathExtension == SpotFile.inlineExtension) }
        let program = (programs.first { $0.deletingPathExtension().lastPathComponent == stem } ?? programs.first)?.lastPathComponent ?? "<program>"
        return "\(Manifest.fileName) names no \(Manifest.mainKey). Add \(Manifest.mainKey) = \"\(program)\" at its top, the program that runs."
    }

    private static func spotFolders(in entries: [URL]) -> [URL] {
        entries.filter { $0.pathExtension == SpotPackage.fileExtension && isFolder($0) }
    }

    private static func isFolder(_ url: URL) -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) && isFolder.boolValue
    }

    private static func state(of path: String) -> [Int] {
        ScanWork.meter?.stat()
        return FileStamp.readEntry(at: path)
    }

    private static func sorted(in folder: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }.sorted()
            .map { folder.appendingPathComponent($0) }
    }
}
