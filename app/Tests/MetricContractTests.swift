import XCTest
@testable import OpenspotCore

final class MetricContractTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-metrics-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: folder)
    }

    private func script(_ name: String, _ text: String, toml: String = "") throws {
        let url = folder.appendingPathComponent(name.inSpotFolder)
        try text.writeScript(to: url, toml: toml)
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: url.path)
    }

    private func power(_ body: String = "printf 'number=power\\nvalue=84\\nmax=100\\nunit=%%\\ncolor=good\\n'") throws {
        try script("power.sh", "#!/bin/sh\n\(body)\n", toml: "[on]\nevery = 5")
    }

    private var scan: ScanResult {
        get throws { try SpotsFolder(url: folder).scan() }
    }

    func testAMetricPrintsItsValue() async throws {
        try power()
        let metric = try XCTUnwrap(try scan.metrics.first)

        let value = try await metric.read(timeout: 60)

        XCTAssertEqual(value, MetricValue(title: "84%", tone: .good, number: .of("value=84\nmax=100\nunit=%\ncolor=good")))
    }

    func testAMetricThatPrintsNonsenseFails() async throws {
        try power("echo nonsense")
        let metric = try XCTUnwrap(try scan.metrics.first)

        do {
            _ = try await metric.read(timeout: 60)
            XCTFail("expected a fault")
        } catch {
            XCTAssertEqual(error as? SpotError, .badMetric)
        }
    }

    func testEachSpotThatNamesTheMenuBarCanShowInIt() throws {
        try script("one.sh", "#!/bin/sh\n")
        try script("two.sh", "#!/bin/sh\n", toml: "places = ['card', 'menubar']\n[on]\n'openspot.panel.open' = true")
        try script("three.sh", "#!/bin/sh\n", toml: "places = ['menubar']\nstay = true")
        try script("four.sh", "#!/bin/sh\n", toml: "[on]\nevery = 5")

        XCTAssertEqual(try scan.refused, [])
        XCTAssertEqual(try scan.scripts.filter { $0.offers(.menuBar) }.map(\.id), ["three", "two"])
    }

    func testAFailedReadKeepsTheLastValueAndMarksItStale() {
        var reading = MetricReading(label: "Cups")
        reading.take(MetricValue(title: "3"))
        reading.markStale()

        XCTAssertEqual(reading.value?.title, "3")
        XCTAssertTrue(reading.isStale)

        reading.take(MetricValue(title: "4"))
        XCTAssertFalse(reading.isStale)
    }

    func testAGaugeStaysBetweenEmptyAndFull() {
        XCTAssertEqual(NumberReading.of("value=2\nmax=1").fill, 1)
        XCTAssertEqual(NumberReading.of("value=-1\nmax=1").fill, 0)
    }

    func testATrendScalesFromZeroToItsHighest() {
        XCTAssertEqual(NumberReading.series("value=10\nvalue=20\nvalue=40").scaledPoints, [0.25, 0.5, 1])
        XCTAssertEqual(NumberReading.series("value=7\nvalue=7").scaledPoints, [1, 1])
        XCTAssertEqual(NumberReading.series("value=0\nvalue=0").scaledPoints, [0, 0])
    }

    func testATrendWithATopValueScalesToIt() {
        XCTAssertEqual(NumberReading.series("value=25\nvalue=50\nmax=100").scaledPoints, [0.25, 0.5])
    }

    func testAPointAboveTheTopValueStaysFull() {
        XCTAssertEqual(NumberReading.series("value=50\nvalue=200\nmax=100").scaledPoints, [0.5, 1])
    }

    func testTheCheckReportsNoFaultsForAGoodFolder() async throws {
        try power()

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, [])
    }

    func testTheCheckReportsARefusedHeaderAndABadMetric() async throws {
        try power("echo nonsense")
        try script("broken.sh", "#!/bin/sh\n", toml: "stay = 'huge'")

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, ["broken: Broken cannot load: spot.toml: stay takes true or false, such as stay = true.", "power: It sent a metric Openspot cannot read."])
    }

    func testTheCheckReportsAListThatFails() async throws {
        try script("tools.sh", "#!/bin/sh\necho gone >&2\nexit 1\n", toml: "")

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, ["tools: gone"])
    }

    func testTheCheckFaultsAPartOrAnActionCalledShow() async throws {
        try script("tools.sh", "#!/bin/sh\nprintf 'button=show\\ntitle=A\\n\\nitem=a\\ntitle=A\\n\\nitem=show\\ntitle=B\\n'\n", toml: "")

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, ["tools: an action cannot be called show", "tools: an item cannot be called show", "tools: the button show runs show, which tools does not declare. Add [actions.show] to its spot.toml"])
    }

    func testTheCheckDoesNotRunAScriptWithCommandsAndNoEvents() async throws {
        let marker = folder.appendingPathComponent("marker")
        try script("once.sh", "#!/bin/sh\ntouch '\(marker.path)'\n", toml: TestSpot.command)

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
    }
}
