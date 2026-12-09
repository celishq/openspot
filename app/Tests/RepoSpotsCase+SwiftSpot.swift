import XCTest
@testable import OpenspotCore

extension RepoSpotsCase {
    @nonobjc nonisolated(nonsending) func swiftSpot(_ name: String, in folder: URL, standIns: [String: String] = [:]) async throws -> URL {
        let copy = folder.appendingPathComponent("built/\(name).spot", isDirectory: true)
        try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: source(of: name), to: copy)
        for (file, text) in standIns { try text.write(to: copy.appendingPathComponent("sources/\(file)"), atomically: true, encoding: .utf8) }
        let build = try XCTUnwrap(SpotBuild(folder: copy))
        try await build.run()
        return build.program
    }

    func typechecks(_ name: String) async throws {
        let spot = source(of: name)
        let sources = try FileManager.default.contentsOfDirectory(atPath: spot.appendingPathComponent("sources").path).filter { $0.hasSuffix(".swift") }
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/swiftc"), arguments: ["-typecheck", "-module-name", "Spot", spot.appendingPathComponent("main.swift").path, try XCTUnwrap(ProcessInfo.processInfo.environment["OPENSPOT_SWIFT"])] + sources.map { spot.appendingPathComponent("sources/\($0)").path }, limit: 300, base: TestEnvironment.values)
    }

    func staying(_ program: URL, as name: String, home: URL, variables: [String: String] = [:]) throws -> ServedSpot {
        try ServedSpot(url: program, name: source(of: name).appendingPathComponent(name).path, folder: home, variables: variables, base: ["PATH": "\(home.appendingPathComponent("tools").path):/usr/bin:/bin", "HOME": home.path])
    }

    func notes(in folder: URL) -> String {
        (try? String(contentsOf: folder.appendingPathComponent("notes"), encoding: .utf8)) ?? ""
    }

    static func note(to folder: URL) -> String {
        """
        func note(_ word: String) {
            let file = "\(folder.appendingPathComponent("notes").path)"
            let old = (try? String(contentsOfFile: file, encoding: .utf8)) ?? ""
            try? (old + word + "\\n").write(toFile: file, atomically: true, encoding: .utf8)
        }
        """
    }
}
