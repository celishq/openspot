import XCTest
@testable import OpenspotCore

final class StoreNewsSpotsTests: RepoSpotsCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = try temporaryFolder()
        let f = folder.path
        try """
            #!/bin/sh
            case "$1" in
              notify) shift; echo "notify $*" >> '\(f)/calls' ;;
              store)
                [ -f '\(f)/fail' ] && { echo 'Openspot isn’t running.' >&2; exit 1; }
                case "$2" in
                  releases) cat '\(f)/mine.json' ;;
                  list)
                    cat '\(f)/list.json'
                    [ ! -f '\(f)/offline' ] || { echo 'Openspot has no network here.' >&2; exit 1; }
                    ;;
                  *) echo "$*" >> '\(f)/calls' ;;
                esac
                ;;
            esac
            """.writeScript(to: folder.appendingPathComponent("tools/openspot"))
    }

    private func run(_ name: String, _ word: String, value: String? = nil, mine: String = "[]", list: String = "[]") throws -> (output: String, calls: [String]) {
        try mine.write(to: folder.appendingPathComponent("mine.json"), atomically: true, encoding: .utf8)
        try list.write(to: folder.appendingPathComponent("list.json"), atomically: true, encoding: .utf8)
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("calls"))
        let script = Repo.root.appendingPathComponent("core/openspot.spot/\(name).sh")
        let environment = ["PATH": "\(folder.appendingPathComponent("tools").path):/usr/bin:/bin", "OPENSPOT_SH": try XCTUnwrap(TestEnvironment.values["OPENSPOT_SH"])]
        let answer = try runSpot(script, [word], input: value.map { "openspot.value=\($0)\n" } ?? "", environment: environment)
        XCTAssertEqual(answer.code, 0, answer.errors)
        let calls = (try? String(contentsOf: folder.appendingPathComponent("calls"), encoding: .utf8)) ?? ""
        return (answer.output, calls.split(separator: "\n").map(String.init))
    }

    private let releases = """
        [{"spot":"cups","title":"Cups","version":2,"state":"approved","event":"e1"},
         {"spot":"pens","title":"Pens","version":1,"state":"waiting","event":"e2"},
         {"spot":"inks","title":"Inks","version":3,"state":"rejected","event":"e3","reason":"It reads | the clipboard."}]
        """

    func testAnApprovalOfYourSpotNotifiesYouAndTheCardListsWhatStillWaits() throws {
        let answer = try run("your-releases", "openspot.store.verdict", value: "cups", mine: releases)

        XCTAssertEqual(answer.calls, ["notify --sound default --icon checkmark.seal --detail Version 2 is in the Store Cups is approved"])
        XCTAssertTrue(answer.output.hasPrefix("frame=\ntitle=Your Releases\ndetail=1 waiting for review\nshown=true\n"), answer.output)
        XCTAssertTrue(answer.output.contains("item=pens\nparent=items\ntitle=Pens\ndetail=Version 1 waiting for review\n"), answer.output)
        XCTAssertFalse(answer.output.contains("item=cups"), answer.output)
    }

    func testARejectionNotifiesYouWithTheAdminsWholeReason() throws {
        let answer = try run("your-releases", "openspot.store.verdict", value: "inks", mine: releases)

        XCTAssertEqual(answer.calls, ["notify --sound default --icon xmark.seal --detail It reads | the clipboard. Inks was rejected"])
    }

    func testARemovalByAnAdminNotifiesYouWithItsReason() throws {
        let removed = #"[{"spot":"cups","title":"Cups","version":2,"state":"removed","event":"e1","reason":"It reads the clipboard."}]"#
        let answer = try run("your-releases", "openspot.store.verdict", value: "cups", mine: removed)

        XCTAssertEqual(answer.calls, ["notify --sound default --icon minus.circle --detail It reads the clipboard. Cups was removed from the Store"])
    }

    func testAShowNotifiesNothingAndHidesTheCardWhenNothingWaits() throws {
        let answer = try run("your-releases", "show", mine: #"[{"spot":"cups","title":"Cups","version":2,"state":"approved","event":"e1"}]"#)

        XCTAssertEqual(answer.calls, [])
        XCTAssertEqual(answer.output, "frame=\ntitle=Your Releases\ndetail=None waiting for review\nshown=false\n")
    }

    func testAnUpdateThatTheKeptListHoldsShowsWhenTheStoreCannotBeReached() throws {
        FileManager.default.createFile(atPath: folder.appendingPathComponent("offline").path, contents: Data())

        let updates = try run("store-updates", "show", list: #"[{"id":"cups","step":"added","copy":"update"}]"#)
        let none = try run("store-updates", "show")

        XCTAssertEqual(updates.output, "frame=\ntitle=Store Updates\ndetail=1 of your spots\nshown=true\n")
        XCTAssertEqual(none.output, "frame=\ntitle=Store Updates\ndetail=Openspot has no network here.\nshown=false\n")
    }

    func testACardStaysHiddenAndSaysWhyWhenTheStoreCannotBeRead() throws {
        FileManager.default.createFile(atPath: folder.appendingPathComponent("fail").path, contents: Data())

        let releases = try run("your-releases", "show")
        let updates = try run("store-updates", "show")

        XCTAssertEqual(releases.output, "frame=\ntitle=Your Releases\ndetail=Openspot isn’t running.\nshown=false\n")
        XCTAssertEqual(updates.output, "frame=\ntitle=Store Updates\ndetail=Openspot isn’t running.\nshown=false\n")
    }

    func testAStoreUpdateNotifiesYouOnceAndTheCardOffersUpdateAll() throws {
        let list = #"[{"id":"cups","step":"added","copy":"update"},{"id":"pens","step":"added"}]"#
        let event = try run("store-updates", "openspot.store.update", value: "1", list: list)
        let show = try run("store-updates", "show", list: list)
        let none = try run("store-updates", "show", list: #"[{"id":"pens","step":"added"}]"#)
        let update = try run("store-updates", "update")

        XCTAssertEqual(event.calls, ["notify --icon arrow.down.circle --action update --detail Click to update all from the Store. 1 of your spots has an update"])
        XCTAssertEqual(show.calls, [])
        XCTAssertEqual(show.output, "frame=\ntitle=Store Updates\ndetail=1 of your spots\nshown=true\n")
        XCTAssertTrue(none.output.hasSuffix("shown=false\n"), none.output)
        XCTAssertEqual(update.calls, ["store update"])
    }

    func testTheReviewQueueReadsOnANewProposalNotOnAClock() throws {
        let spot = try XCTUnwrap(try SpotsFolder(url: Repo.root.appendingPathComponent("admin")).scan().spots.first { $0.name == "Review Queue" })

        XCTAssertTrue(spot.triggers.events.contains(EventName.storeProposal))
        XCTAssertNil(spot.triggers.every)
    }
}
