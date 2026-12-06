import XCTest
@testable import OpenspotCore

final class SpotSampleTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-sample-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func spot(_ toml: String = "title = 'Timer'", named name: String = "timer") throws -> Spot {
        let url = folder.spotFile(name)
        try "#!/bin/sh\nprintf 'item=r\\ntitle=Real row\\n'\n".writeScript(to: url, toml: toml)
        return try XCTUnwrap(try SpotFile(file: url, id: name)?.spots.first)
    }

    private func write(_ text: String, to name: String, of spot: String = "timer") throws {
        let url = folder.appendingPathComponent("\(spot).spot/samples/\(name)")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func testTheSamplesOfASpotAreItsSavedFramesInTheOrderOfTheirNames() throws {
        let timer = try spot()
        try write("item=b\ntitle=Second\n", to: "2-almost-done.frame")
        try write("item=a\ntitle=First\n", to: "1-five-minutes-left.frame")
        try write("item=c\ntitle=Note\n", to: "notes.txt")

        let samples = SpotSample.read(in: timer.folder)

        XCTAssertEqual(samples.map(\.title), ["Five minutes left", "Almost done"])
        XCTAssertEqual(samples.map { $0.frame.items.map(\.title) }, [["First"], ["Second"]])
    }

    func testASampleAnswersToItsNameWithOrWithoutItsExtension() throws {
        let timer = try spot()
        try write("item=a\ntitle=First\n", to: "1-first.frame")

        let sample = try XCTUnwrap(SpotSample.read(in: timer.folder).first)

        XCTAssertTrue(sample.isNamed("1-first"))
        XCTAssertTrue(sample.isNamed("1-first.frame"))
        XCTAssertFalse(sample.isNamed("first"))
    }

    func testASpotWithNoSamplesFolderHasNoSample() throws {
        XCTAssertEqual(SpotSample.read(in: try spot().folder), [])
        XCTAssertFalse(SpotSample.exists(in: try spot().folder))
    }

    func testANameOfOnlyAnOrderHasNoTitle() throws {
        let timer = try spot()
        try write("item=a\ntitle=First\n", to: "1.frame")

        XCTAssertEqual(SpotSample.read(in: timer.folder).map(\.title), [""])
        XCTAssertTrue(SpotSample.exists(in: timer.folder))
    }

    func testAScriptNamedSampleBesideASpotIsNoSampleAndNoSpot() throws {
        let timer = try spot()
        try "#!/bin/sh\nprintf 'item=s\\ntitle=Ran\\n'\n".writeScript(to: timer.url.deletingLastPathComponent().appendingPathComponent("sample.sh"))

        XCTAssertEqual(SpotSample.read(in: try spot().folder), [])
        XCTAssertEqual(try SpotFile(file: timer.url, id: "timer")?.spots.count, 1)
    }

    func testASampleReadsTheViewsOfItsSpot() throws {
        let cups = try spot("title = 'Cups'\nviews = ['liquid.swift']", named: "cups")
        try write("frame=\nclass=gap-inner\n\nliquid=glass\nclass=h-20\n", to: "1-full.frame", of: "cups")

        let sample = try XCTUnwrap(SpotSample.read(in: cups.folder, kinds: cups.kinds).first)

        XCTAssertEqual(sample.frame.tree.node("glass")?.source?.hasSuffix("/cups.spot/liquid.swift"), true)
    }
}
