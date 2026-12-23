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
        XCTAssertEqual(try reach("uses = { timer = '', clipboard = '' }").level, .staysOnYourMac)
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']").level, .staysOnYourMac)
        XCTAssertEqual(try reach("uses = { clipboard-read = '' }").level, .staysOnYourMac)
        XCTAssertEqual(try reach("uses = { network = '' }").level, .sendsWhatYouGive)
        XCTAssertEqual(try reach("uses = { browser = '' }").level, .sendsWhatYouGive)
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads your trades.\"").level, .sharesYourData)
        XCTAssertEqual(try reach("uses = { full-access = '' }").level, .fullAccess)
        XCTAssertEqual(try reach("views = ['week.swift']").level, .staysOnYourMac)
        XCTAssertEqual(try reach("uses = { app = '' }").level, .fullAccess)
        XCTAssertEqual(try reach("[uses.app]\n\"theme use\" = \"Switches the theme.\"").level, .staysOnYourMac)
        XCTAssertEqual(try reach("[uses.app]\n\"state backup\" = \"Backs you up.\"").level, .fullAccess)
    }

    private let channels = "[settings]\nfrom = { type = '[channel]', title = 'From' }\n"

    func testASpotThatTakesChannelsReads() throws {
        XCTAssertEqual(try reach(channels).level, .staysOnYourMac)
        XCTAssertEqual(try reach(channels).line(runsByItself: false), "Stays on your Mac. It reads the messages of the channels you pick, only when you use it.")
        XCTAssertEqual(try reach("[uses.network]\n\"api.example.com\" = \"Sends.\"\n" + channels).level, .sharesYourData)
        XCTAssertTrue(try reach("uses = { network = '' }\n" + channels).isUnlisted)
    }

    func testASpotThatTakesChannelsIsKeptApartFromOneThatSendsUnlessItComesWithOpenspot() throws {
        var taking = try spot("taking", channels)
        let sending = SpotReach(spot: try spot("sending", "uses = { network = '' }"))
        XCTAssertFalse(SpotReach(spot: taking).joins(sending))
        taking.isCore = true
        XCTAssertTrue(SpotReach(spot: taking).joins(sending))
    }

    func testASpotThatNamesThePagesItOpensSendsOnlyThere() throws {
        let toml = "[uses.browser]\n\"mail.google.com\" = \"Opens Gmail.\"\n"
        XCTAssertEqual(try reach(toml).sends, .sites(["mail.google.com"]))
        XCTAssertEqual(try reach(toml + channels).line(runsByItself: true), "Shares your data. It reads the messages of the channels you pick and sends what it reads to mail.google.com, also when you aren't using it.")
        let naming = try spot("naming", toml)
        XCTAssertNil(naming.pageRefusal("https://mail.google.com/mail/vf-1"))
        for other in ["https://evil.example/mail.google.com", "https://mail.google.com@evil.example/", "https://evil.example\\@mail.google.com/", "file:///etc/hosts", "mail.google.com"] {
            XCTAssertNotNil(naming.pageRefusal(other), other)
        }
        XCTAssertNil(try spot("any", "uses = { browser = '' }").pageRefusal("https://evil.example"))
        XCTAssertTrue(naming.fence(in: [:])?.words(data: "/tmp/d", temp: "/tmp/t", home: "/tmp/h").last?.contains("(deny lsopen)") == true)
    }

    func testASpotThatNamesItsSitesOpensNoLinkByItself() throws {
        func opens(_ toml: String) throws -> Bool {
            try spot("one", toml).fence(in: [:])?.words(data: "/tmp/d", temp: "/tmp/t", home: "/tmp/h").last?.contains("(deny lsopen)") == false
        }
        let sites = "[uses.network]\n\"api.example.com\" = \"Reads.\"\n"
        XCTAssertFalse(try opens(sites))
        XCTAssertFalse(try opens(sites + "[uses.browser]\n\"github.com\" = \"Opens.\"\n"))
        XCTAssertTrue(try opens("[uses]\nbrowser = \"Opens.\"\n" + sites))
        XCTAssertTrue(try opens("[uses]\nnetwork = \"Reads.\"\n"))
    }

    func testTheReviewSaysThatASpotReadsAndAnswersItsChannels() throws {
        let package = try SpotPackage(naming: [
            SpotPackage.File(path: "codes.spot/codes.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "codes.spot/spot.toml", isExecutable: false, contents: Data("title = 'Codes'\n[uses.browser]\n\"mail.google.com\" = \"Opens Gmail.\"\n\(channels)".utf8))
        ])

        let review = try ReviewSpot(spot: package, folder: folder)

        XCTAssertEqual(review.level, .sharesYourData)
        XCTAssertEqual(review.canDo.facts(in: .reads).map(\.words), ["Messages of the channels you pick"])
        XCTAssertEqual(review.canDo.facts(in: .sends).map(\.words), ["mail.google.com"])
        XCTAssertEqual(review.canDo.facts(in: .also).map(\.words), ["Answers the messages of those channels"])
    }

    func testASpotThatReadsTheTimelineOfAnotherSpotReads() throws {
        XCTAssertEqual(try reach("uses = { timeline = '' }").level, .staysOnYourMac)
        XCTAssertEqual(try reach("uses = { spots = '' }").level, .staysOnYourMac)
        XCTAssertEqual(try reach("uses = { timeline = '', spots = '', paste = '' }").level, .sharesYourData)
        XCTAssertEqual(try reach("uses = { timeline = '', spots = '' }").line(runsByItself: false), "Stays on your Mac. It reads the timelines of your other spots, only when you use it.")
    }

    func testEachLevelSaysWhatItMeansInOneLine() throws {
        XCTAssertEqual(try reach("").line(runsByItself: false), "Stays on your Mac. It gets only what you give it.")
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']\nuses = { clipboard-read = '' }").line(runsByItself: false), "Stays on your Mac. It reads /tmp/openspot-taxes and your clipboard, only when you use it.")
        XCTAssertEqual(try reach("uses = { network = '' }").line(runsByItself: false), "Sends only what you give it, to any site. It can't read your files.")
        XCTAssertEqual(try reach("[uses.network]\n\"api.example.com\" = \"Reads prices.\"").line(runsByItself: false), "Sends only what you give it, to api.example.com. It can't read your files.")
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads your trades.\"").line(runsByItself: false), "Shares your data. It reads /tmp/openspot-taxes and sends what it reads to api.koinly.io, only when you use it.")
        XCTAssertEqual(try reach("uses = { full-access = '' }").line(runsByItself: false), "Full access. It can do everything you can. Install it only if you trust the developer.")
    }

    func testAReadSaysWhenItHappens() throws {
        XCTAssertEqual(try reach("uses = { screen = '' }").line(runsByItself: true), "Stays on your Mac. It reads your screen, also when you aren't using it.")
        XCTAssertEqual(try reach("files = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads your trades.\"").line(runsByItself: true), "Shares your data. It reads /tmp/openspot-taxes and sends what it reads to api.koinly.io, also when you aren't using it.")
    }

    func testOnlyASpotThatCanSendWhatItReadsIsMarked() {
        XCTAssertEqual(SpotLevel.allCases.filter(\.isMarked), [.sharesYourData, .fullAccess])
        XCTAssertEqual(SpotLevel.allCases.map(\.title), ["Stays on Your Mac", "Sends Only What You Give It", "Shares Your Data", "Full Access"])
    }

    func testTheReviewNamesWhatItReadsAndWhereItSends() throws {
        let package = try SpotPackage(naming: [
            SpotPackage.File(path: "tax.spot/tax.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            SpotPackage.File(path: "tax.spot/spot.toml", isExecutable: false, contents: Data("title = 'Tax'\nfiles = ['/tmp/openspot-taxes']\n[uses.network]\n\"api.koinly.io\" = \"Uploads your trades.\"\n".utf8))
        ])

        let review = try ReviewSpot(spot: package, folder: folder)

        XCTAssertEqual(review.level, .sharesYourData)
        XCTAssertEqual(review.canDo.facts(in: .reads).map(\.words), ["/tmp/openspot-taxes"])
        XCTAssertEqual(review.canDo.facts(in: .sends).map(\.words), ["api.koinly.io"])
        let text = try review.answer(["show"])
        XCTAssertTrue(text.contains("value=Tax\\nShares your data. It reads /tmp/openspot-taxes and sends what it reads to api.koinly.io, only when you use it.\\n"), text)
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

        XCTAssertEqual(checked.level, .staysOnYourMac)
        XCTAssertEqual(unchecked.level, .fullAccess)
        XCTAssertTrue(unchecked.canDo.facts.map(\.words).contains("Everything you can"))
        XCTAssertEqual(unbuilt.level, .staysOnYourMac)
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
