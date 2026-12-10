import XCTest
@testable import OpenspotCore

@MainActor
final class OwnAppTests: XCTestCase {
    private var products: URL {
        Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
    }

    private func app(_ name: String, in folder: URL) throws -> (program: URL, client: URL, config: URL) {
        let contents = folder.appendingPathComponent("\(name).app/Contents", isDirectory: true)
        let program = contents.appendingPathComponent("MacOS/\(name)")
        let client = contents.appendingPathComponent("Helpers/openspot")
        let config = folder.appendingPathComponent("\(name)-config", isDirectory: true)
        try FileManager.default.createDirectory(at: program.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: products.appendingPathComponent("OpenspotStandIn"), to: program)
        try BuiltClient.copy(to: client)
        let plist: [String: String] = ["CFBundleExecutable": name, "CFBundleIdentifier": "dev.openspot.\(name)", "OpenspotDevState": config.path]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: contents.appendingPathComponent("Info.plist"))
        return (program, client, config)
    }

    private func start(_ program: URL, running script: URL, config: URL, folder: URL) throws -> (process: Process, quit: FileHandle) {
        let process = Process()
        process.executableURL = program
        process.arguments = ["spots", products.appendingPathComponent("openspot-sentry").path, script.path, folder.path]
        process.environment = TestEnvironment.values.merging(["HOME": folder.path, "OPENSPOT_CONFIG": config.path]) { $1 }
        let input = Pipe()
        process.standardInput = input
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        addTeardownBlock {
            try? input.fileHandleForWriting.close()
            process.terminate()
        }
        return (process, input.fileHandleForWriting)
    }

    private func socket(of config: URL) -> String? {
        guard let real = realpath(config.path, nil) else { return nil }
        defer { free(real) }
        return SocketPath.of(config: String(cString: real))
    }

    func testASpotReachesTheAppThatRanItThoughItRunsTheCommandOfAnotherApp() async throws {
        let folder = try temporaryFolder()
        let first = try app("First", in: folder)
        let second = try app("Second", in: folder)
        let code = folder.appendingPathComponent("code")
        let script = folder.appendingPathComponent("work.sh")
        try "#!/bin/sh\ncat > /dev/null\n'\(second.client.path)' setting set tone first 2> '\(folder.path)/errors'; echo $? > '\(code.path)'\n".writeScript(to: script)
        let idle = folder.appendingPathComponent("idle.sh")
        try "#!/bin/sh\ncat > /dev/null\n".writeScript(to: idle)

        let other = try start(second.program, running: idle, config: second.config, folder: folder.appendingPathComponent("second", isDirectory: true))
        try await wait("the socket of the second app") { self.socket(of: second.config).map { FileManager.default.fileExists(atPath: $0) } == true }
        let own = try start(first.program, running: script, config: first.config, folder: folder.appendingPathComponent("first", isDirectory: true))
        try await wait("the call of the spot") { ((try? String(contentsOf: code, encoding: .utf8)) ?? "").hasSuffix("\n") }

        let errors = (try? String(contentsOf: folder.appendingPathComponent("errors"), encoding: .utf8)) ?? ""
        XCTAssertEqual(try String(contentsOf: code, encoding: .utf8), "0\n", errors)
        XCTAssertEqual(ConfigFile(url: first.config.appendingPathComponent("config.toml")).read().setting("tone", of: "work"), "first")
        XCTAssertNil(ConfigFile(url: second.config.appendingPathComponent("config.toml")).read().setting("tone", of: "work"))
        for app in [own, other] {
            try app.quit.write(contentsOf: Data("quit\n".utf8))
            try await wait("the quit of an app") { !app.process.isRunning }
        }
    }
}
