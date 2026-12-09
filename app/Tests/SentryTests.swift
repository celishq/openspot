import XCTest
@testable import OpenspotCore

@MainActor
final class SentryTests: XCTestCase {
    private var products: URL {
        Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
    }

    private func parent(ending: Bool) async throws -> (parent: Process, group: pid_t, sentry: pid_t) {
        let folder = try temporaryFolder()
        let script = folder.appendingPathComponent("sleep.sh")
        try "#!/bin/sh\n/bin/sleep 60\n".writeScript(to: script)
        let parent = Process()
        parent.executableURL = products.appendingPathComponent("OpenspotStandIn")
        parent.arguments = ["sentry", products.appendingPathComponent("openspot-sentry").path, script.path] + (ending ? ["end"] : [])
        let output = Pipe()
        parent.standardOutput = output
        try parent.run()
        var line = ""
        while !line.hasSuffix("\n") {
            let data = output.fileHandleForReading.availableData
            guard !data.isEmpty else { break }
            line += String(decoding: data, as: UTF8.self)
        }
        let words = line.split(whereSeparator: \.isWhitespace).compactMap { pid_t($0) }
        XCTAssertEqual(words.count, 2, line)
        return (parent, words.first ?? 0, words.last ?? 0)
    }

    func testAKilledParentLeavesNoProcessOfItsSpots() async throws {
        let (parent, group, _) = try await parent(ending: false)
        XCTAssertEqual(kill(-group, 0), 0)

        kill(parent.processIdentifier, SIGKILL)

        try await wait("the end of the spot's group") { kill(-group, 0) != 0 }
    }

    func testAParentThatEndsTheSentryLeavesItsSpotsAlone() async throws {
        let (_, group, sentry) = try await parent(ending: true)

        try await wait("the end of the sentry") { kill(sentry, 0) != 0 }

        XCTAssertEqual(kill(-group, 0), 0)
        kill(-group, SIGKILL)
    }
}
