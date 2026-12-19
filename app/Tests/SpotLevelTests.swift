import XCTest
@testable import OpenspotCore

final class SpotLevelTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func spot(_ name: String, _ toml: String) throws -> Spot {
        let url = folder.appendingPathComponent("\(name).spot/\(name).sh")
        try "#!/bin/sh\n".writeScript(to: url, toml: "main = '\(name).sh'\ntitle = '\(name.capitalized)'\n\(toml)")
        return try XCTUnwrap(SpotFile(file: url, id: name)?.spots.first)
    }

    private func reach(_ toml: String) throws -> SpotReach {
        SpotReach(spot: try spot("probe", toml))
    }

    func testTheLevelComesFromWhatTheSpotReadsAndWhereItSends() throws {
        XCTAssertEqual(try reach("uses = { timer = '', clipboard = '' }").level, .keepsToItself)
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']").level, .reads)
        XCTAssertEqual(try reach("uses = { clipboard-read = '' }").level, .reads)
        XCTAssertEqual(try reach("uses = { network = '' }").level, .sends)
        XCTAssertEqual(try reach("uses = { browser = '' }").level, .sends)
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads your trades.\"").level, .readsAndSends)
        XCTAssertEqual(try reach("uses = { full-access = '' }").level, .fullAccess)
        XCTAssertEqual(try reach("views = ['week.swift']").level, .keepsToItself)
        XCTAssertEqual(try reach("uses = { app = '' }").level, .fullAccess)
        XCTAssertEqual(try reach("[uses.app]\n\"theme use\" = \"Switches the theme.\"").level, .keepsToItself)
        XCTAssertEqual(try reach("[uses.app]\n\"state backup\" = \"Backs you up.\"").level, .fullAccess)
    }

    func testASpotThatReadsTheTimelineOfAnotherSpotReads() throws {
        XCTAssertEqual(try reach("uses = { timeline = '' }").level, .keepsToItself)
        XCTAssertEqual(try reach("uses = { spots = '' }").level, .keepsToItself)
        XCTAssertEqual(try reach("uses = { timeline = '', spots = '', paste = '' }").level, .readsAndSends)
        XCTAssertEqual(try reach("uses = { timeline = '', spots = '' }").line, "Reads the timelines of your other spots. It has no way to send anything.")
    }

    func testEachLevelSaysWhatItMeansInOneLine() throws {
        XCTAssertEqual(try reach("").line, "Keeps to itself. It can't read your files or reach the internet, and gets only what you give it.")
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']\nuses = { clipboard-read = '' }").line, "Reads /tmp/openspot-taxes and your clipboard. It has no way to send anything.")
        XCTAssertEqual(try reach("uses = { network = '' }").line, "Can reach the internet. It can't read your files, and gets only what you give it.")
        XCTAssertEqual(try reach("[uses.network]\n\"api.example.com\" = \"Reads prices.\"").line, "Sends only to api.example.com. It can't read your files, and gets only what you give it.")
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads your trades.\"").line, "Reads /tmp/openspot-taxes and sends to api.koinly.io.")
        XCTAssertEqual(try reach("uses = { full-access = '' }").line, "Can do everything you can. Use it only if you trust its author.")
    }

    func testTheReviewNamesWhatItReadsAndWhereItSends() throws {
        let package = try SpotPackage(naming: [
            SpotPackage.File(path: "tax.spot/tax.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "tax.spot/spot.toml", isExecutable: false, contents: Data("title = 'Tax'\nfiles = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads your trades.\"\n".utf8))
        ])

        let review = try ReviewSpot(spot: package, folder: folder)

        XCTAssertEqual(review.level, .readsAndSends)
        XCTAssertEqual(review.canDo.facts(in: .reads).map(\.words), ["/tmp/openspot-taxes"])
        XCTAssertEqual(review.canDo.facts(in: .sends).map(\.words), ["api.koinly.io"])
        let text = try review.answer(["show"])
        XCTAssertTrue(text.contains("value=Tax\\nReads /tmp/openspot-taxes and sends to api.koinly.io.\\n"), text)
    }

    func testWhatItCanDoKeepsItsRowsInOrderAndFoldsManyFoldersIntoOne() throws {
        let folders = (1...5).map { "/tmp/openspot-cache-\($0)" }
        let package = try SpotPackage(naming: [
            SpotPackage.File(path: "junk.spot/junk.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "junk.spot/spot.toml", isExecutable: false, contents: Data("title = 'Junk'\nfiles = [\(folders.map { "'\($0)'" }.joined(separator: ", "))]\nuses = { clipboard = '' }\n".utf8)),
        ])

        let canDo = try ReviewSpot(spot: package, folder: folder).canDo

        XCTAssertEqual(canDo.facts.map(\.row), [.reads, .also])
        XCTAssertEqual(canDo.facts(in: .reads).map(\.words), ["5 folders"])
        XCTAssertEqual(canDo.facts(in: .reads).first?.detail, (folders.prefix(3) + ["and 2 more"]).joined(separator: "\n"))
        XCTAssertEqual(canDo.facts(in: .sends), [])
        XCTAssertEqual(canDo.keys.filter { $0.hasPrefix("reads.") }, folders.map { "reads.folder.\($0)" })
    }

    func testTheRunsRowSaysWhenTheSpotRunsWithoutSayingRunsAgain() throws {
        let package = try SpotPackage(naming: [
            SpotPackage.File(path: "tick.spot/tick.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "tick.spot/spot.toml", isExecutable: false, contents: Data("title = 'Tick'\n[on]\n\"openspot.panel.open\" = true\n".utf8)),
        ])

        let canDo = try ReviewSpot(spot: package, folder: folder).canDo

        XCTAssertEqual(canDo.facts(in: .runs).map(\.words), ["When the panel opens"])
    }

    func testManyFoldersFoldInTheOrderOfItsFiles() throws {
        let folders = ["z", "b", "y", "a"].map { "/tmp/openspot-\($0)" }
        let package = try SpotPackage(naming: [
            SpotPackage.File(path: "junk.spot/junk.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "junk.spot/spot.toml", isExecutable: false, contents: Data("title = 'Junk'\nfiles = [\(folders.map { "'\($0)'" }.joined(separator: ", "))]\n".utf8)),
        ])

        let canDo = try ReviewSpot(spot: package, folder: folder).canDo

        XCTAssertEqual(canDo.facts(in: .reads).first?.detail, (folders.prefix(3) + ["and 1 more"]).joined(separator: "\n"))
    }

    func testABuiltViewThatOpenspotCannotCheckMakesItsSpotFullAccess() throws {
        let view = Data("import SwiftUI\n".utf8)
        let files = [
            SpotPackage.File(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = 'Cups'\nviews = ['liquid.swift']\n".utf8)),
            SpotPackage.File(path: "cups.spot/liquid.swift", isExecutable: false, contents: view),
        ]
        let carried = SpotPackage.File(path: ViewLibrary.path(beside: "cups.spot/liquid.swift", text: view), isExecutable: false, contents: Data("built".utf8))

        let checked = try ReviewSpot(spot: try SpotPackage(naming: files + [carried]), folder: folder)
        let unchecked = try ReviewSpot(spot: try SpotPackage(naming: files + [carried]), folder: folder, lacksTools: true)
        let unbuilt = try ReviewSpot(spot: try SpotPackage(naming: files), folder: folder, lacksTools: true)

        XCTAssertEqual(checked.level, .keepsToItself)
        XCTAssertEqual(unchecked.level, .fullAccess)
        XCTAssertTrue(unchecked.canDo.facts.map(\.words).contains("Everything you can"))
        XCTAssertEqual(unbuilt.level, .keepsToItself)
    }

    func testCheckSpotsFailsOnASpotThatReadsAndCanReachAnySite() async throws {
        _ = try spot("leaky", "files = ['/tmp/openspot-taxes']\nuses = { network = 'Sends.' }")
        _ = try spot("listed", "files = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads your trades.\"")

        let findings = await SpotCheck(folder: SpotsFolder(url: folder)).findings().filter { $0.fault.contains("any site") }

        XCTAssertEqual(findings.map(\.spot), ["leaky"])
        XCTAssertEqual(findings.first?.fault, "Leaky reads your things and can reach any site. Name each site it sends to in [uses.network] of its spot.toml, or let it read nothing.")
    }

    func testTwoSpotsJoinOnlyWhenTogetherTheySendNothingTheyRead() throws {
        let reader = try reach("files = ['/tmp/openspot-taxes']")
        let sender = try reach("uses = { network = '' }")
        let keeper = try reach("")
        let lister = try reach("files = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads.\"")
        let other = try reach("[uses.network]\n\"evil.test\" = \"Sends.\"")

        XCTAssertFalse(reader.joins(sender))
        XCTAssertFalse(sender.joins(reader))
        XCTAssertTrue(reader.joins(keeper))
        XCTAssertTrue(sender.joins(keeper))
        XCTAssertTrue(lister.joins(reader))
        XCTAssertFalse(lister.joins(other))
        XCTAssertTrue(lister.joins(try reach("[uses.network]\n\"api.koinly.io\" = \"Uploads.\"")))
    }

    @MainActor
    func testABindingAndAnEventKeepAReaderAndASenderApart() throws {
        let reader = try spot("reader", "files = ['/tmp/openspot-taxes']")
        let sender = try spot("sender", "uses = { network = '' }")

        XCTAssertEqual(SpotRuns.join(of: reader, and: sender), "Openspot keeps Reader and Sender apart, since together they could send what one of them reads.")
        XCTAssertNil(SpotRuns.join(of: reader, and: try spot("keeper", "")))
    }

    func testAListedTableLimitsTheCallsAndTheSpotsASpotReaches() throws {
        let caller = try spot("caller", "[uses.app]\n\"theme use\" = \"Switches the theme.\"\n[uses.spots]\n\"clipboard-history\" = \"Opens your history.\"")
        let app = try XCTUnwrap(SpotUseCall(name: "theme use", rule: CallRule(use: .app, used: "used a theme")))
        let spots = try XCTUnwrap(SpotUseCall(name: "setting get", rule: CallRule(use: .spots, used: "read a setting")))

        XCTAssertNil(CommandAPI.unlisted(app, arguments: ["theme", "use", "dark"], by: caller))
        XCTAssertEqual(CommandAPI.unlisted(app, arguments: ["panel", "press", "x"], by: caller), "Caller calls `openspot panel press`, which its [uses.app] doesn't list. Add \"panel press\" there.")
        XCTAssertNil(CommandAPI.unlisted(spots, arguments: ["setting", "get", "--spot", "clipboard-history", "kept"], by: caller))
        XCTAssertEqual(CommandAPI.unlisted(spots, arguments: ["setting", "get", "--spot", "wallet", "seed"], by: caller), "Caller reaches the spot wallet, which its [uses.spots] doesn't list. Add \"wallet\" there.")
    }
}
