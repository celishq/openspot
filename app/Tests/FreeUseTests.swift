import XCTest
@testable import OpenspotCore

final class FreeUseTests: XCTestCase {
    private func spot(_ toml: String) throws -> Spot {
        let url = try temporaryFolder().appendingPathComponent("probe.spot/probe.sh")
        try "#!/bin/sh\n".writeScript(to: url, toml: "main = 'probe.sh'\ntitle = 'Probe'\n\(toml)")
        return try XCTUnwrap(SpotFile(file: url, id: "probe")?.spots.first)
    }

    private func call(_ words: String...) throws -> SpotUseCall {
        try XCTUnwrap(SpotUseCall(arguments: words, of: "probe"), words.joined(separator: " "))
    }

    func testAHarmlessCallNeedsNoUse() throws {
        let plain = try spot("")

        for words in [["clipboard", "copy", "a"], ["color", "pick"], ["timer", "list"], ["timeline", "list"], ["attachment", "add", "text=a"]] {
            XCTAssertTrue(plain.grants(try XCTUnwrap(SpotUseCall(arguments: words, of: "probe"))), words.joined(separator: " "))
        }
        XCTAssertFalse(plain.grants(try call("clipboard", "read")))
        XCTAssertFalse(plain.grants(try call("screen", "shot")))
    }

    func testASpotWithEachOldNameLoadsAndKeepsItsLevel() throws {
        let old = try spot("uses = { color = '', clipboard = 'Copies.', timer = '', timeline = '', attachment = '', browser = '' }")

        XCTAssertEqual(old.uses, SpotUse.free.union([.open]))
        XCTAssertTrue(old.isAttachmentSource)
        XCTAssertEqual(SpotReach(spot: old).level, .seesWhatYouGive)
        XCTAssertEqual(SpotReach(spot: try spot("uses = { clipboard = '', calendar = '' }")).level, .staysOnYourMac)
    }

    func testRecordCoversAScreenshotButAScreenshotUseNeverRecords() throws {
        XCTAssertTrue(try spot("uses = { record = '' }").grants(try call("screen", "shot")))
        XCTAssertFalse(try spot("uses = { screen = '' }").grants(try call("screen", "record", "start")))
    }

    func testASpotThatNamesThePlaceAttachmentFillsTheField() throws {
        let source = try spot("places = ['attachment']\n[on]\n\"openspot.attachment.pick\" = \"browsers\"")

        XCTAssertTrue(source.isAttachmentSource)
        XCTAssertFalse(source.isOnPanel)
    }

    func testTheTimelineOfAnotherSpotNeedsTimelineBesideSpots() throws {
        let words = ["timeline", "list", "--spot", "clipboard"]
        let call = try XCTUnwrap(CommandLineCall(arguments: words, spot: "probe"))

        XCTAssertEqual(CommandAPI.unlisted(call, arguments: words, by: try spot("uses = { spots = '' }")), "Probe reads the timeline of another spot, which needs `timeline` beside `spots` in the `uses` of its spot.toml.")
        XCTAssertNil(CommandAPI.unlisted(call, arguments: words, by: try spot("uses = { spots = '', timeline = '' }")))
    }

    func testTheReviewListsNoHarmlessUse() throws {
        let package = try SpotPackage(naming: [
            SpotPackage.File(path: "probe.spot/probe.sh", isExecutable: true, contents: Data("#!/bin/sh\nopenspot clipboard copy a\n".utf8)),
            SpotPackage.File(path: "probe.spot/spot.toml", isExecutable: false, contents: Data("main = 'probe.sh'\ntitle = 'Probe'\nuses = { clipboard = 'Copies.', power = 'Stays awake.' }".utf8))
        ])

        XCTAssertEqual(try ReviewSpot(spot: package, folder: nil).uses, [.power])
    }

    func testASpotThatQuitsAppsWaitsForNoPermission() throws {
        XCTAssertEqual(try spot("uses = { apps = '' }").needs, [])
        XCTAssertEqual(SpotUse.apps.mayNeed, [.automation])
    }

    func testAScriptGetsEachCallThatItsUsesGrant() throws {
        func calls(_ toml: String) throws -> Set<String> {
            Set(UseCommand.all(for: try spot(toml).callableUses).map { $0.words.joined(separator: " ") })
        }

        XCTAssertTrue(try calls("uses = { reminders = '', browser = '' }").isSuperset(of: ["browser open", "browser close", "timer add"]))
        XCTAssertTrue(try calls("").isSuperset(of: ["browser open", "clipboard copy", "open"]))
        XCTAssertTrue(try calls("uses = { reminders = '' }").isDisjoint(with: ["browser open", "browser close", "screen shot"]))
        XCTAssertTrue(try calls("uses = { record = '' }").contains("screen shot"))
    }

    func testACallToItsOwnActionsReachesNoOtherSpot() throws {
        let undeclared = { (code: String) in
            let package = try SpotPackage(naming: [
                SpotPackage.File(path: "probe.spot/probe.sh", isExecutable: true, contents: Data("#!/bin/sh\n\(code)\n".utf8)),
                SpotPackage.File(path: "probe.spot/spot.toml", isExecutable: false, contents: Data("main = 'probe.sh'\ntitle = 'Probe'".utf8))
            ])
            return CodeFind.finds(in: package, id: "probe") { _ in false }.filter(\.isUndeclared).map(\.subject)
        }

        XCTAssertEqual(try undeclared("echo 'Run: openspot spot run probe add front=a'"), [])
        XCTAssertEqual(try undeclared("openspot spot run other add"), ["undeclared.spots"])
        XCTAssertEqual(try undeclared("openspot spot run probe-2 add"), ["undeclared.spots"])
        XCTAssertEqual(try undeclared("openspot spot run probe add; openspot spot remove probe"), ["undeclared.spots"])
    }
}
