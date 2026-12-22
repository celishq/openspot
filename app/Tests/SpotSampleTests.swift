import XCTest
@testable import OpenspotCore

final class SpotSampleTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = try temporaryFolder()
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

    func testASampleShowsAPictureOfTheFolderOfItsSpot() throws {
        let looks = folder.appendingPathComponent("notes.spot/looks", isDirectory: true)
        try FileManager.default.createDirectory(at: looks, withIntermediateDirectories: true)
        try Data([1]).write(to: looks.appendingPathComponent("Paper.jpg"))
        try write("picture=a\nvalue=looks/Paper.jpg\n\npicture=b\nvalue=looks/None.jpg\n\npicture=c\nvalue=../notes.spot/looks/Paper.jpg\n", to: "1-paper.frame", of: "notes")

        let sample = try XCTUnwrap(SpotSample.read(in: folder.appendingPathComponent("notes.spot")).first)

        XCTAssertEqual(sample.frame, Frame(text: "picture=a\nvalue=\(looks.path)/Paper.jpg\n\npicture=b\nvalue=looks/None.jpg\n\npicture=c\nvalue=../notes.spot/looks/Paper.jpg\n", kinds: BlockKind.all))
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

    func testEachSampleGivesTheCardTheTitleAndDetailOfItsFrame() throws {
        let timer = try spot("title = 'Timer'\ndetail = 'Counts down'")
        try write("frame=\ndetail=Five minutes left\n\nitem=a\ntitle=First\n", to: "1-five.frame")
        try write("frame=\ntitle=Tea\ndetail=Almost done\n", to: "2-almost.frame")

        let samples = SpotSamples.read(of: timer)

        XCTAssertEqual(samples.card(of: "1-five.frame", for: timer).title, "Timer")
        XCTAssertEqual(samples.card(of: "1-five.frame", for: timer).subtitle, "Five minutes left")
        XCTAssertEqual(samples.card(of: "2-almost.frame", for: timer).title, "Tea")
        XCTAssertEqual(samples.card(of: "2-almost.frame", for: timer).subtitle, "Almost done")
    }

    func testTheCardOfASpotWhoseSampleDrawsNoFaceIsItsPlainCardAtItsOwnSizeWithItsFirstSamplesWords() throws {
        let timer = try spot("title = 'Timer'\nsize = 'wide'")
        try write("frame=\ndetail=Five minutes left\nactive=true\n\nitem=a\ntitle=First\n", to: "1-five.frame")

        let card = SpotSamples.read(of: timer).card
        let bare = SpotSamples.read(of: try spot("title = 'Bare'\nsize = 'small'", named: "bare")).card

        XCTAssertEqual(card.size, .wide)
        XCTAssertEqual(card.state.subtitle, "Five minutes left")
        XCTAssertTrue(card.state.isActive)
        XCTAssertEqual(bare.size, .small)
        XCTAssertEqual(bare.state.title, "Bare")
        XCTAssertFalse(bare.state.isActive)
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

    func testTheCardOfASpotThatIsNotInstalledIsPlainWhereItsSampleDrawsAViewOfItsOwn() throws {
        let cups = try spot("title = 'Cups'\nsize = 'wide'\nviews = ['liquid.swift']", named: "cups")
        try write("frame=\ndetail=Three cups\nclass=gap-inner\n\nliquid=glass\nclass=hidden card:flex\n", to: "1-full.frame", of: "cups")
        try write("frame=\nclass=gap-inner\n\ntext=count\nclass=hidden card:flex\nvalue=3\n\nliquid=glass\nclass=card:hidden\n", to: "2-plain.frame", of: "cups")

        let staged = SpotSamples.read(of: cups, drawsViews: false)
        let installed = SpotSamples.read(of: cups)

        XCTAssertEqual(staged.card.size, .wide)
        XCTAssertEqual(staged.card.state.face, .empty)
        XCTAssertEqual(staged.card.state.subtitle, "Three cups")
        XCTAssertEqual(staged.face(of: "1-full.frame"), .empty)
        XCTAssertEqual(staged.card(of: "1-full.frame", for: cups).face, .empty)
        XCTAssertTrue(staged.hidesView(of: "1-full.frame"))
        XCTAssertTrue(staged.face(of: "2-plain.frame").draws(on: .wide))
        XCTAssertFalse(staged.hidesView(of: "2-plain.frame"))
        XCTAssertTrue(installed.card.state.face.draws(on: .wide))
        XCTAssertFalse(installed.hidesView(of: "1-full.frame"))
    }
}
