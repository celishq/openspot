import XCTest
@testable import OpenspotCore

@MainActor
final class OptimizeRunTests: SpotRunsCase {
    private var client: URL {
        folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
    }

    override var environment: [String: String] {
        super.environment.merging(["PATH": "\(client.deletingLastPathComponent().path):/usr/bin:/bin"]) { _, new in new }
    }

    override func setUp() async throws {
        try await super.setUp()
        try BuiltClient.copy(to: client)
        takeCalls()
        _ = try await OptimizeSpot.build(into: folder)
        try script("asker", toml: "\(TestSpot.command)\n[bindings]\noptimizer = { spot = 'optimize' }", log: "asker-log", "'\(client.path)' run optimizer.optimize < '\(path("given"))' > '\(path("out"))' 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")
    }

    private func optimize(_ bytes: Data) async throws -> Data {
        try bytes.write(to: URL(fileURLWithPath: path("given")))
        _ = try scanned()
        let asker = try XCTUnwrap(runs.byID["asker"])
        asker.pressCard()
        try await wait("the end of the run") { self.log("done").count == 1 && asker.calls.isEmpty }
        return try Data(contentsOf: URL(fileURLWithPath: path("out")))
    }

    func testABigOpaquePictureComesOutAsASmallerJPEGOfAtMost2048Pixels() async throws {
        let picture = try TestPicture.png(width: 3000, height: 1500)

        let out = try await optimize(picture)

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertLessThan(out.count, picture.count)
        XCTAssertEqual(TestPicture.read(out).type, "public.jpeg")
        XCTAssertEqual(TestPicture.read(out).width, 2048)
    }

    func testAPictureWithSeeThroughPixelsStaysAPNG() async throws {
        let out = try await optimize(try TestPicture.png(width: 3000, height: 1500, seeThrough: true))

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(TestPicture.read(out).type, "public.png")
        XCTAssertEqual(TestPicture.read(out).width, 2048)
    }

    func testBytesThatAreNoPictureFailWithOneLine() async throws {
        let out = try await optimize(Data("plain words".utf8))

        XCTAssertNotEqual(log("done"), ["0"])
        XCTAssertEqual(out, Data())
        XCTAssertEqual(log("errors").last, "Optimize takes a picture, such as a PNG or a JPEG.")
    }
}
