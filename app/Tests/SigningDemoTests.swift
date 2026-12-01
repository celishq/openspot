import XCTest
@testable import OpenspotCore

final class SigningDemoTests: XCTestCase {
    private static let wanted = "OPENSPOT_SIGNING_DEMO"

    private func verify(_ file: URL, in root: URL) async throws -> CommandAnswer {
        let environment = ["OPENSPOT_CONFIG": root.path, "OPENSPOT_SPOTS": root.appendingPathComponent("spots").path]
        let arguments = ["spot", "verify", file.path]
        let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: environment))
        let work = try XCTUnwrap(CommandAPI(mac: Mac(), places: .test(environment), app: FakeRunningApp()).work(for: call, request: .test(arguments, in: environment), input: { "" }))
        return await work()
    }

    func testEachDemoFileGivesItsVerifyOutcome() async throws {
        let root = try temporaryFolder()
        let folder = root.appendingPathComponent("demo", isDirectory: true)
        var demo = SigningDemo(work: root.appendingPathComponent("work", isDirectory: true))

        try demo.write(to: folder)

        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: folder.path)), Set(SigningDemo.outcomes.keys))
        for (name, outcome) in SigningDemo.outcomes {
            let answer = try await verify(folder.appendingPathComponent(name), in: root)
            let text = answer.output + answer.errors
            XCTAssertEqual(answer.code == 0, outcome.passes, "\(name): \(text)")
            for words in outcome.words { XCTAssertTrue(text.contains(words), "\(name) does not say \(words): \(text)") }
        }
    }

    func testWriteTheDemoFilesForMakeSigningDemo() throws {
        guard let path = ProcessInfo.processInfo.environment[Self.wanted], !path.isEmpty else {
            throw XCTSkip("Only make signing-demo writes the demo files.")
        }
        var demo = SigningDemo(work: try temporaryFolder())
        try demo.write(to: URL(fileURLWithPath: path, isDirectory: true))
    }
}
