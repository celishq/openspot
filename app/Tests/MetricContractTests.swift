import XCTest
@testable import OpenspotCore

final class MetricContractTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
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
        try power("echo nonsense=yes")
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
        try script("three.sh", "#!/bin/sh\n", toml: "places = ['menubar']")
        try script("four.sh", "#!/bin/sh\n", toml: "[on]\nevery = 5")

        XCTAssertEqual(try scan.refused, [])
        XCTAssertEqual(try scan.scripts.filter { $0.offers(.menuBar) }.map(\.id), ["three", "two"])
    }

    func testTheCheckReportsNoFaultsForAGoodFolder() async throws {
        try power()

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, [])
    }

    func testTheCheckReportsARefusedHeaderAndABadMetric() async throws {
        try power("echo nonsense=yes")
        try script("broken.sh", "#!/bin/sh\n", toml: "files = ['a']")

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, ["broken: Broken cannot load: spot.toml: files takes folders that start with / or ~, such as files = [\"~/Library/Caches\"], and got a.", "power: It sent a metric Openspot cannot read."])
    }

    func testTheCheckReportsAListThatFails() async throws {
        try script("tools.sh", "#!/bin/sh\necho gone >&2\nexit 1\n", toml: "")

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, ["tools: gone"])
    }

    func testTheCheckFaultsAPartOrAnActionCalledShow() async throws {
        try script("tools.sh", "#!/bin/sh\nprintf 'button=show\\ntitle=A\\n\\nitem=a\\ntitle=A\\n'\n", toml: "")
        try script("list.sh", "#!/bin/sh\nprintf 'item=a\\ntitle=A\\n\\nitem=show\\ntitle=B\\n'\n", toml: "")

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults.sorted(), ["list: an item cannot be called show", "tools: an action cannot be called show", "tools: the button show runs show, which tools does not declare. Add [actions.show] to its spot.toml"])
    }

    func testTheCheckDoesNotRunAScriptWithCommandsAndNoEvents() async throws {
        let marker = folder.appendingPathComponent("marker")
        try script("once.sh", "#!/bin/sh\ntouch '\(marker.path)'\n", toml: TestSpot.command)

        let faults = await SpotCheck(folder: SpotsFolder(url: folder)).faults()

        XCTAssertEqual(faults, [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
    }
}
