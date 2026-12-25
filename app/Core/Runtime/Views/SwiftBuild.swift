import Foundation

struct SwiftBuild: Sendable {
    struct File: Equatable, Sendable {
        let name: String
        let data: Data
    }

    static let kinds = ["arm64", "x86_64"]
    static let platform = "apple-macos26.0"

    let tools: URL
    var limit = ShellCommand.limit

    func output(of files: [File], flags: [String], kinds: [String?], toolsFault: String?, fault: String) async throws -> Data {
        if let toolsFault, !(await hasTools()) { throw SpotError.fault(toolsFault) }
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-build-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: place) }
        let paths = try Self.write(files, in: place)
        var parts: [String] = []
        for kind in kinds {
            let part = place.appendingPathComponent(kind ?? "host").path
            parts.append(part)
            do {
                try await run("swiftc", flags + (kind.map { ["-target", "\($0)-\(Self.platform)"] } ?? []) + paths + ["-o", part])
            } catch let error as SpotError {
                throw SpotError.fault("\(fault) \(error.reason)")
            }
        }
        guard parts.count > 1 else { return try Data(contentsOf: URL(fileURLWithPath: parts[0])) }
        let joined = place.appendingPathComponent("joined")
        try await run("lipo", ["-create"] + parts + ["-output", joined.path])
        return try Data(contentsOf: joined)
    }

    func symbols(of files: [File], checking name: String, flags: [String], fault: String) async throws -> (names: [String], demangled: [String]) {
        let place = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-check-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: place) }
        let paths = try Self.write(files, in: place)
        do {
            try await run("swiftc", flags + ["-c", "-working-directory", place.path] + paths)
        } catch let error as SpotError {
            throw SpotError.fault("\(fault) \(error.reason)")
        }
        let object = place.appendingPathComponent((name as NSString).deletingPathExtension + ".o")
        let names = try await read("nm", ["-u", object.path]).split(separator: "\n").compactMap { $0.split(separator: " ").last.map(String.init) }
        let swift = names.filter { $0.hasPrefix("_$s") }
        let demangled = swift.isEmpty ? [] : try await read("xcrun", ["swift-demangle", "--compact"], input: swift.map { String($0.dropFirst()) }.joined(separator: "\n") + "\n").split(separator: "\n").map(String.init)
        guard demangled.count == swift.count else { throw SpotError.fault("\(fault) Openspot cannot read the names that \(name) calls.") }
        let texts = Dictionary(zip(swift, demangled), uniquingKeysWith: { first, _ in first })
        return (names, names.map { texts[$0] ?? $0 })
    }

    private static func write(_ files: [File], in place: URL) throws -> [String] {
        let sources = place.appendingPathComponent("sources", isDirectory: true)
        var paths: [String] = []
        for file in files {
            let url = sources.appendingPathComponent(file.name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try file.data.write(to: url)
            paths.append(url.path)
        }
        return paths
    }

    func hasTools() async -> Bool {
        (try? await run("xcode-select", ["-p"])) != nil
    }

    private func run(_ name: String, _ arguments: [String]) async throws {
        _ = try await read(name, arguments)
    }

    private func read(_ name: String, _ arguments: [String], input: String? = nil) async throws -> String {
        let process = ScriptProcess(url: tools.appendingPathComponent(name), arguments: arguments, mode: .once(input: input), limit: limit)
        var output: [String] = []
        do {
            for try await frame in process.start() { output.append(frame) }
            return output.joined(separator: "\n")
        } catch SpotError.failed {
            let lines = process.errors.split(separator: "\n").map(String.init)
            let line = lines.first { $0.contains("error:") } ?? lines.last ?? "\(name) failed."
            throw SpotError.fault(Self.withoutFolders(line))
        }
    }

    private static func withoutFolders(_ line: String) -> String {
        guard line.hasPrefix("/"), let colon = line.firstIndex(of: ":") else { return line }
        let path = line[..<colon]
        return String(line[(path.lastIndex(of: "/").map { line.index(after: $0) } ?? path.startIndex)...])
    }
}
