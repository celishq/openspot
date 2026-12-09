import XCTest
@testable import OpenspotCore

@MainActor
final class SwiftHelperTests: XCTestCase {
    private static let program = """
    import Foundation
    var held: String?
    Openspot.calls { call in
        switch call.arguments.first {
        case "a": held = call.id
        case "b":
            Openspot.openspot(["probe", "b"])
            Openspot.openspot(["probe", "a"], for: held ?? "")
            Openspot.end(held ?? "")
            Openspot.end(call.id)
            Openspot.openspot(["probe", "after"], for: held ?? "")
        default: break
        }
    } stop: { _ in
    } end: {
        exit(0)
    }
    dispatchMain()
    """

    func testEachCommandOfACallCarriesTheLinkOfThatCallAloneAndNoLinkAfterItsEnd() async throws {
        let folder = try temporaryFolder()
        let main = folder.appendingPathComponent("main.swift")
        try Self.program.write(to: main, atomically: true, encoding: .utf8)
        let built = folder.appendingPathComponent("program")
        let helper = try XCTUnwrap(ProcessInfo.processInfo.environment["OPENSPOT_SWIFT"])
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/swiftc"), arguments: ["-module-name", "Spot", main.path, helper, "-o", built.path], limit: 300, base: TestEnvironment.values)
        let tools = folder.appendingPathComponent("tools")
        try "#!/bin/sh\necho \"$2 ${OPENSPOT_LINK:-none}\" >> '\(folder.path)/links'\n".writeScript(to: tools.appendingPathComponent("openspot"))
        let script = try ServedSpot(url: built, name: built.path, folder: folder, variables: [:], base: ["PATH": "\(tools.path):/usr/bin:/bin", "HOME": folder.path])
        defer { script.stop() }
        let frames = script.start()

        script.send(text: "call=1\ntoken=LA\narg=a\n\ncall=2\ntoken=LB\narg=b\n\n")

        for try await frame in frames where CallMarks(text: frame).ends.contains("2") { break }
        try await wait("the three commands") { self.links(in: folder).count == 3 }
        XCTAssertEqual(links(in: folder), ["b LB", "a LA", "after none"])
    }

    private func links(in folder: URL) -> [String] {
        ((try? String(contentsOf: folder.appendingPathComponent("links"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }
}
