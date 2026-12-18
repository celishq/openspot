import XCTest
@testable import OpenspotCore

final class ReviewQueueSpotTests: RepoSpotsCase {
    private var folder: URL!
    private var script: URL {
        Repo.root.appendingPathComponent("admin").spotFile("review-queue")
    }

    override func setUp() async throws {
        folder = try temporaryFolder()
        let waiting = #"[{"event":"e2","spot":"mugs","title":"Mugs","version":"1","author":"@bob","created":2000},{"event":"e1","spot":"cups","title":"Cups","version":"3","author":"@alice","created":1000,"tests":true}]"#
        try Data(waiting.utf8).write(to: folder.appendingPathComponent("waiting.json"))
        try """
        #!/bin/sh
        echo "$*" >> '\(folder.path)/calls'
        case "$1 $2" in
          'store proposed') cat '\(folder.path)/waiting.json' ;;
          'store approve') printf '[{"event":"e2","spot":"mugs","title":"Mugs","version":"1","author":"@bob","created":2000}]' > '\(folder.path)/waiting.json' ;;
          'store open') echo '\(folder.path)/files' ;;
          'store list') printf '[{"item":"plates","title":"Plates","store":"/relay"},{"item":"notes","title":"Notes"}]' ;;
        esac
        """.writeScript(to: folder.appendingPathComponent("tools/openspot"))
        try "#!/bin/sh\necho \"$1\" > '\(folder.path)/opened'\n".writeScript(to: folder.appendingPathComponent("tools/open"))
    }

    private func run(_ arguments: [String], _ input: String = "") throws -> String {
        let ran = try runSpot(script, arguments, input: input, environment: [
            "PATH": "\(folder.path)/tools:/usr/bin:/bin", "OPENSPOT_DATA": folder.path, "HOME": folder.path,
            "OPENSPOT_SH": Repo.root.appendingPathComponent("app/Shell/openspot.sh").path,
        ])
        XCTAssertEqual(ran.code, 0, ran.errors)
        return ran.output
    }

    func testItCountsTheWaitingReleasesNewestFirst() throws {
        let shown = try run(["show"], "input.openspot.event=openspot.panel.open\n")

        XCTAssertTrue(shown.hasPrefix("frame=\ndetail=2 waiting\n") && shown.contains("number=count\nvalue=2\n"), shown)
        XCTAssertLessThan(try XCTUnwrap(shown.range(of: "item=e2")).lowerBound, try XCTUnwrap(shown.range(of: "item=e1")).lowerBound)
        XCTAssertTrue(shown.contains("title=Cups 3\ndetail=") && shown.contains(" ago · @alice · Tests\n") && shown.contains(" ago · @bob · No tests\n"), shown)
    }

    func testAnApprovedReleaseKeepsItsPlaceWithAMarkUntilTheNextOpen() throws {
        _ = try run(["show"], "input.openspot.event=openspot.panel.open\n")

        _ = try run(["approve"], "input.openspot.item=e1\n")
        let after = try run(["show"])
        let reopened = try run(["show"], "input.openspot.event=openspot.panel.open\n")

        XCTAssertTrue(after.contains("number=count\nvalue=1\n"), after)
        XCTAssertTrue(after.contains("item=e1\nparent=items\ntitle=Cups 3\ndetail=") && after.contains("icon=checkmark.circle\ncolor=good"), after)
        XCTAssertFalse(reopened.contains("item=e1"), reopened)
    }

    func testRejectSendsTheReasonAndShowInFinderOpensTheFolderOfItsFiles() throws {
        _ = try run(["show"], "input.openspot.event=openspot.panel.open\n")

        _ = try run(["reject"], "input.openspot.item=e2\ninput.reason=It reads the clipboard.\n")
        _ = try run(["reveal"], "input.openspot.item=e1\n")

        XCTAssertTrue(try read("calls", in: folder).contains("store reject e2 It reads the clipboard.\n"))
        XCTAssertEqual(try read("opened", in: folder), "\(folder.path)/files\n")
    }

    func testItListsEachSpotOfTheStoreWithRemoveInPlaceOfApprove() throws {
        let shown = try run(["show"], "input.openspot.event=openspot.panel.open\n")

        XCTAssertTrue(shown.contains("button=remove\nparent=items\ntitle=Remove from Store\n"), shown)
        XCTAssertTrue(shown.contains("item=plates\nparent=items\ntitle=Plates\ndetail=In the Store\nicon=bag\nhides=approve\nhides=reject\nhides=reveal\n"), shown)
        XCTAssertTrue(shown.contains("item=e1\nparent=items\n") && shown.contains("hides=remove\n"), shown)
        XCTAssertFalse(shown.contains("item=notes"), shown)
    }

    func testRemoveSendsTheSpotAndTheReason() throws {
        _ = try run(["remove"], "input.openspot.item=plates\ninput.reason=It reads the clipboard.\n")

        XCTAssertTrue(try read("calls", in: folder).contains("store remove plates It reads the clipboard.\n"))
    }

    func testRejectAndRemoveWithNoReasonAskForItAndSendNothing() throws {
        let before = (try? read("calls", in: folder)) ?? ""

        let reject = try run(["reject"], "input.openspot.item=e2\n")
        let remove = try run(["remove"], "input.openspot.item=plates\n")

        XCTAssertEqual(reject, "form=reject\ntitle=Reject\n\nfield=reason\ntitle=Reason\nplaceholder=Why, for the author\nrequired=true\n")
        XCTAssertEqual(remove, "form=remove\ntitle=Remove from Store\n\nfield=reason\ntitle=Reason\nplaceholder=Why, for the author\nrequired=true\n")
        XCTAssertEqual((try? read("calls", in: folder)) ?? "", before)
    }
}
