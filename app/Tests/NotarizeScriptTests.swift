import XCTest

final class NotarizeScriptTests: XCTestCase {
    private func notarize(printing submission: String) throws -> (status: Int32, text: String) {
        let folder = try temporaryFolder()
        try """
        #!/bin/sh
        case "$1 $2" in
          "notarytool submit") printf '%s\\n' '\(submission)' ;;
          "notarytool log") echo "log of $3" ;;
          "stapler staple") echo stapled ;;
        esac

        """.writeScript(to: folder.appendingPathComponent("xcrun"))
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [Repo.root.appendingPathComponent("scripts/notarize.sh").path, "App.dmg", "profile", folder.appendingPathComponent("notary.log").path]
        process.environment = ["PATH": folder.path + ":/usr/bin:/bin"]
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    func testARejectedDMGStopsWithTheLogOfAppleAndIsNotStapled() throws {
        let run = try notarize(printing: "  id: abc-1\n  status: Invalid")

        XCTAssertEqual(run.status, 1)
        XCTAssertTrue(run.text.contains("log of abc-1"), run.text)
        XCTAssertFalse(run.text.contains("stapled"), run.text)
    }

    func testAnUploadThatFailsStopsWithItsOwnWords() throws {
        let run = try notarize(printing: "Error: No network.")

        XCTAssertEqual(run.status, 1)
        XCTAssertTrue(run.text.contains("Error: No network."), run.text)
        XCTAssertFalse(run.text.contains("log of"), run.text)
    }

    func testAnAcceptedDMGIsStapled() throws {
        let run = try notarize(printing: "  id: abc-1\n  status: Accepted")

        XCTAssertEqual(run.status, 0)
        XCTAssertTrue(run.text.contains("stapled"), run.text)
    }
}
