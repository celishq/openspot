import XCTest
@testable import OpenspotCore

@MainActor
final class SentryTests: XCTestCase {
    private var products: URL {
        Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
    }

    private var sentryProgram: URL {
        products.appendingPathComponent("openspot-sentry")
    }

    private func pids(in folder: URL) -> [pid_t] {
        let text = (try? String(contentsOf: folder.appendingPathComponent("pids"), encoding: .utf8)) ?? ""
        return text.split(whereSeparator: \.isWhitespace).compactMap { pid_t($0) }
    }

    private func openspot(running program: String) async throws -> (parent: Process, quit: FileHandle, sentry: pid_t, folder: URL) {
        let folder = try temporaryFolder()
        let script = folder.appendingPathComponent("work.sh")
        let pids = folder.appendingPathComponent("pids").path
        try "#!/bin/sh\ncat > /dev/null\n\(program.replacingOccurrences(of: "PIDS", with: "'\(pids)'"))\n".writeScript(to: script)
        let parent = Process()
        parent.executableURL = products.appendingPathComponent("OpenspotStandIn")
        parent.arguments = ["spots", sentryProgram.path, script.path, folder.path]
        parent.environment = TestEnvironment.values.merging(["HOME": folder.path]) { $1 }
        let input = Pipe()
        let output = Pipe()
        parent.standardInput = input
        parent.standardOutput = output
        try parent.run()
        var line = ""
        while !line.hasSuffix("\n") {
            let data = output.fileHandleForReading.availableData
            guard !data.isEmpty else { break }
            line += String(decoding: data, as: UTF8.self)
        }
        let sentry = try XCTUnwrap(pid_t(line.trimmingCharacters(in: .whitespacesAndNewlines)), line)
        addTeardownBlock {
            parent.terminate()
            kill(sentry, SIGKILL)
            for id in self.pids(in: folder) { kill(-id, SIGKILL) }
        }
        return (parent, input.fileHandleForWriting, sentry, folder)
    }

    func testAKilledOpenspotLeavesNoProcessOfItsSpotsThoughOneIgnoresTheStopAfterItsProgramExits() async throws {
        let (parent, _, sentry, folder) = try await openspot(running: "(trap '' TERM; exec /bin/sleep 60) </dev/null >/dev/null 2>&1 &\necho $$ $! > PIDS.part && mv PIDS.part PIDS")
        try await wait("the program and its child") { self.pids(in: folder).count == 2 }
        let (group, child) = (pids(in: folder)[0], pids(in: folder)[1])
        try await wait("the end of the program") { kill(group, 0) != 0 }

        kill(parent.processIdentifier, SIGKILL)

        try await wait("the end of the child") { kill(child, 0) != 0 && kill(-group, 0) != 0 }
        try await wait("the end of the sentry") { kill(sentry, 0) != 0 }
    }

    func testAKilledOpenspotStopsAChildOfARunInAGroupOfItsOwnThatCalledIt() async throws {
        let (parent, _, sentry, folder) = try await openspot(running: "perl -e 'setpgrp(0, 0); exec @ARGV' /bin/sh -c \"'\(BuiltClient.url.path)' setting set tone kept </dev/null >/dev/null 2>PIDS.err; echo \\$? > PIDS.code; echo \\$$ > PIDS.part && mv PIDS.part PIDS; exec /bin/sleep 60\" </dev/null >/dev/null 2>&1 &\nwait")
        try await wait("the child") { self.pids(in: folder).count == 1 }
        let child = pids(in: folder)[0]
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("pids.code"), encoding: .utf8), "0\n", (try? String(contentsOf: folder.appendingPathComponent("pids.err"), encoding: .utf8)) ?? "")

        kill(parent.processIdentifier, SIGKILL)

        try await wait("the end of the child") { kill(child, 0) != 0 }
        try await wait("the end of the sentry") { kill(sentry, 0) != 0 }
    }

    func testAQuitOfOpenspotLeavesNoProcessOfItsSpotsThoughTheyIgnoreTheStop() async throws {
        let (parent, quit, sentry, folder) = try await openspot(running: "trap '' TERM\n/bin/sleep 60 </dev/null >/dev/null 2>&1 &\necho $$ > PIDS.part && mv PIDS.part PIDS\nwait")
        try await wait("the program") { self.pids(in: folder).count == 1 }
        let group = pids(in: folder)[0]

        try quit.write(contentsOf: Data("quit\n".utf8))

        try await wait("the quit of Openspot") { !parent.isRunning }
        XCTAssertEqual(parent.terminationStatus, 0)
        try await wait("the end of the spot's group") { kill(-group, 0) != 0 }
        try await wait("the end of the sentry") { kill(sentry, 0) != 0 }
    }

    func testAQuitAfterTheSentryWasKilledLeavesNoProcessOfItsSpots() async throws {
        let (parent, quit, sentry, folder) = try await openspot(running: "trap '' TERM\n/bin/sleep 60 </dev/null >/dev/null 2>&1 &\necho $$ > PIDS.part && mv PIDS.part PIDS\nwait")
        try await wait("the program") { self.pids(in: folder).count == 1 }
        let group = pids(in: folder)[0]

        kill(sentry, SIGKILL)
        try await wait("a new sentry") { self.children(of: parent.processIdentifier).contains { $0 != sentry } }
        let next = try XCTUnwrap(children(of: parent.processIdentifier).first { $0 != sentry })
        addTeardownBlock { kill(next, SIGKILL) }
        try quit.write(contentsOf: Data("quit\n".utf8))

        try await wait("the quit of Openspot") { !parent.isRunning }
        try await wait("the end of the spot's group") { kill(-group, 0) != 0 }
        try await wait("the end of the new sentry") { kill(next, 0) != 0 }
    }

    private func children(of parent: pid_t) -> [pid_t] {
        var found = [pid_t](repeating: 0, count: 64)
        let count = proc_listchildpids(parent, &found, Int32(found.count * MemoryLayout<pid_t>.size))
        return found.prefix(max(0, Int(count))).filter { child in
            var name = [CChar](repeating: 0, count: 64)
            proc_name(child, &name, UInt32(name.count))
            return String(cString: name) == "openspot-sentry"
        }
    }

    func testTheSentryLeavesAGroupWhoseLeaderStartedAtAnotherTimeAlone() async throws {
        let parent = Process()
        parent.executableURL = URL(fileURLWithPath: "/bin/sleep")
        parent.arguments = ["60"]
        let other = Process()
        other.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        other.arguments = ["-e", "setpgrp(0, 0); exec '/bin/sleep', '60'"]
        try parent.run()
        try other.run()
        let group = other.processIdentifier
        addTeardownBlock {
            kill(parent.processIdentifier, SIGKILL)
            kill(-group, SIGKILL)
        }
        try await wait("the group of its own") { getpgid(group) == group }
        let sentry = Process()
        sentry.executableURL = sentryProgram
        sentry.arguments = [String(parent.processIdentifier)]
        let input = Pipe()
        sentry.standardInput = input
        try sentry.run()
        addTeardownBlock { kill(sentry.processIdentifier, SIGKILL) }
        try input.fileHandleForWriting.write(contentsOf: Data("+\(group) \(ProcessStart.of(group) + 1)\n".utf8))

        kill(parent.processIdentifier, SIGKILL)

        try await wait("the end of the sentry") { !sentry.isRunning }
        XCTAssertEqual(kill(-group, 0), 0)
    }
}
