import XCTest
@testable import OpenspotCore

@MainActor
final class SpotRunsFrameTests: SpotRunsCase {
    func testAnActionsFrameWithABlockReplacesTheWholeSheet() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nbutton=go\\ntitle=Go\\n\\ntext=a\\nvalue=A\\n\\ntext=b\\nvalue=B\\n' ;;
          go) printf 'frame=\\nclass=gap-inner\\n\\ntext=only\\nvalue=Only\\n' ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the parts") { sheet.panel?.parts.count == 3 }

        sheet.press(try XCTUnwrap(sheet.panel?.parts.first))

        try await wait("the new picture") { sheet.panel?.parts.map(\.id) == ["only"] }
        try await wait("the end of each call") { sheet.calls.isEmpty }
        XCTAssertEqual(log(), ["show", "go"])
    }

    func testTheAnswerOfAnActKeepsItsFramesApartWhenTheSpotPrintsNoBlankLineBeforeTheMark() async throws {
        try script(toml: "", "printf 'frame=\\ntitle=One\\n\\nitem=a\\ntitle=A\\n---\\nframe=\\ntitle=Two\\n\\nitem=b\\ntitle=B\\n'")
        let spot = try XCTUnwrap(try scanned().scripts.first)

        let text = try await runs.answer(of: spot, "go", limit: 60)

        XCTAssertEqual(text.components(separatedBy: "\n\n").filter { !$0.isEmpty }.map { $0.split(separator: "\n").first.map(String.init) ?? "" }, ["frame=", "item=a", "frame=", "item=b"], text)
    }

    func testEachFrameOfAnActThatTurnsTheSheetToRowsShows() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nbutton=go\\ntitle=Go\\n\\ntext=a\\nvalue=A\\n' ;;
          go) printf 'item=x\\ntitle=X\\n---\\n'; sleep 0.3; printf 'item=y\\ntitle=Y\\n' ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the parts") { sheet.panel?.parts.count == 2 }

        sheet.press(try XCTUnwrap(sheet.panel?.parts.first))

        try await wait("the second rows") { sheet.list.all.map(\.title) == ["X", "Y"] }
    }

    func testALaterFrameWithNoRootChangesOnlyTheBlocksItPrintsAndANewIdJoins() async throws {
        try script(toml: "", """
        printf 'frame=\\nclass=grid grid-cols-2 gap-inner\\n\\ntext=a\\nvalue=A\\n\\ntext=b\\nvalue=B\\n---\\n'
        printf 'text=b\\nvalue=B2\\n\\ntext=c\\nvalue=C\\nclass=col-span-2\\n'
        """)
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}

        try await wait("the merged picture") { sheet.panel?.parts.map(\.id) == ["a", "b", "c"] && sheet.calls.isEmpty }
        XCTAssertEqual(sheet.panel?.parts.map(\.title), ["A", "B2", "C"])
        XCTAssertEqual(sheet.panel?.tree.children, ["a", "b", "c"])
    }

    func testALaterFrameWithNoRootAddsARowWithANewIdToTheList() async throws {
        try script(toml: "", "printf 'frame=\\n\\nitem=a\\ntitle=A\\n---\\n'\nprintf 'item=b\\ntitle=B\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}

        try await wait("the two rows") { sheet.list.shown.map(\.run) == ["a", "b"] && sheet.calls.isEmpty }
        XCTAssertEqual(sheet.list.shown.map(\.title), ["A", "B"])
    }

    func testALaterFrameWithARootEmptiesWhatItDoesNotPrint() async throws {
        try script(toml: "", "printf 'frame=\\nclass=gap-inner\\n\\nbox=list\\nrole=list\\n\\ntext=a\\nparent=list\\nvalue=A\\n\\ntext=a2\\nvalue=A\\n---\\n'\nprintf 'frame=\\nclass=gap-inner\\n\\ntext=t\\nvalue=T\\n'")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}

        try await wait("the second picture") { sheet.panel?.parts.map(\.id) == ["t"] && sheet.calls.isEmpty }
        XCTAssertEqual(sheet.list.shown.map(\.run), [])
    }

    func testAFrameOfOnlyARootKeepsThePicture() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'item=a\\ntitle=A\\n' ;;
          press) printf 'frame=\\ntitle=Other\\n---\\n'; \(untilRelease) ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 && sheet.calls.isEmpty }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the running call") { sheet.calls.first?.status?.title == "Other" }
        XCTAssertEqual(sheet.list.shown.map(\.run), ["a"])
        XCTAssertEqual(sheet.state.title, "Script")
        openGate()
    }

    func testProgressInAHeadShowsOnTheRunningCall() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'item=a\\ntitle=A\\n' ;;
          press) printf 'frame=\\nprogress=0.4\\ntitle=Copying\\ndetail=2 of 5\\nicon=sparkles\\n---\\n'; \(untilRelease) ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 && sheet.calls.isEmpty }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the progress") { sheet.calls.first?.status?.fill == 0.4 }
        XCTAssertEqual(sheet.calls.first?.status, CallStatus(title: "Copying", detail: "2 of 5", icon: .symbol("sparkles"), fill: 0.4))
        XCTAssertEqual(sheet.list.shown.map(\.run), ["a"])
        openGate()
    }

    func testAMainGaugeOfARunningCallIsNoLongerItsProgress() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'item=a\\ntitle=A\\n' ;;
          press) printf 'frame=\\nclass=gap-inner\\n\\nnumber=g\\nvalue=40\\nmax=100\\n---\\n'; \(untilRelease) ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 && sheet.calls.isEmpty }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the gauge") { sheet.panel?.parts.map(\.id) == ["g"] }
        XCTAssertNil(sheet.calls.first?.status?.fill)
        openGate()
    }

    func testAReadThatEndsWithOnlyAHeadShowsNothingAndKeepsItsHead() async throws {
        try script(toml: "", """
        if [ -f '\(path("second"))' ]; then printf 'box=list\\nrole=list\\nrecents=false\\n'; else touch '\(path("second"))'; printf 'item=a\\ntitle=A\\n'; fi
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 && sheet.calls.isEmpty }

        sheet.show(need: .change)

        try await wait("the empty answer") { sheet.list.shown.isEmpty && sheet.calls.isEmpty }
        XCTAssertFalse(sheet.spot.keepsRecent)
    }

    func testAFrameOfAStayingScriptWithARootReplacesAll() async throws {
        try script(toml: "stay = true", """
        while IFS= read -r line; do
          case "$line" in
            call=*) call=${line#call=} ;;
            arg=show) printf 'end=%s\\n\\nitem=a\\ntitle=A\\n---\\n' "$call" ;;
            arg=press) printf 'end=%s\\n---\\n' "$call"; printf 'frame=\\nclass=gap-inner\\n\\ntext=peer\\nvalue=Peer\\n---\\n' ;;
          esac
        done
        """)
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}
        try await wait("the row") { sheet.list.shown.count == 1 }

        sheet.pick(try XCTUnwrap(sheet.list.selectedItem))

        try await wait("the peer picture") { sheet.panel?.parts.map(\.id) == ["peer"] }
        XCTAssertEqual(sheet.list.shown.map(\.run), [])
    }

    func testALaterFrameOfAStayingScriptWithNoRootMergesIntoTheFrameOfItsCall() async throws {
        try script(toml: "stay = true", """
        while IFS= read -r line; do
          case "$line" in
            call=*) call=${line#call=}; printf 'call=%s\\n---\\n' "$call" ;;
            arg=show) printf 'frame=\\nclass=gap-inner\\n\\ntext=a\\nvalue=A\\n\\ntext=b\\nvalue=B\\n---\\ntext=b\\nvalue=B2\\n---\\nend=%s\\n---\\n' "$call" ;;
          esac
        done
        """)
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}

        try await wait("the merged picture") { sheet.panel?.parts.map(\.title) == ["A", "B2"] }
    }

    func testAStayingScriptAddsPointsToItsSeriesWithoutPrintingTheList() async throws {
        try script(toml: "stay = true", """
        while IFS= read -r line; do
          case "$line" in
            call=*) call=${line#call=}; printf 'call=%s\\n---\\n' "$call" ;;
            arg=show) printf 'frame=\\nclass=gap-inner\\n\\nnumber=cpu\\nvariant=series\\nvalue=1\\nvalue=2\\nvalue=3\\nkeep=4\\n---\\nnumber=cpu\\nvariant=series\\nadd=4\\n---\\nnumber=cpu\\nvariant=series\\nadd=5\\nadd=6\\n---\\nend=%s\\n---\\n' "$call" ;;
          esac
        done
        """)
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}

        try await wait("the points after two adds") { sheet.panel?.parts.first?.number?.points == [3, 4, 5, 6] }
    }

    func testAStayingReadThatEndsWithOnlyAHeadKeepsThePictureThatCameBeforeIt() async throws {
        try script(toml: "stay = true", """
        while IFS= read -r line; do
          case "$line" in
            call=*) call=${line#call=} ;;
            arg=show) printf 'item=a\\ntitle=A\\n---\\n'; printf 'end=%s\\n---\\n' "$call" ;;
          esac
        done
        """)
        let sheet = try sheet()
        var isReady = false
        runs.panelOpened()

        sheet.open { isReady = true }

        try await wait("the answer") { isReady }
        XCTAssertEqual(sheet.list.shown.map(\.run), ["a"])
    }

    func testAnOutdatedAnswerChangesNothingAndAReadFollowsItsEnd() async throws {
        try script(toml: "", """
        v=$(\(TestSpot.input("value")))
        case "$1" in
          show) printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=%s\\n\\nfield=b\\ntype=bool\\nvalue=%s\\n' "$(cat '\(path("a"))' 2>/dev/null || echo false)" "$(cat '\(path("b"))' 2>/dev/null || echo false)" ;;
          a) \(untilRelease); echo "$v" > '\(path("a"))'; printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=%s\\n\\nfield=b\\ntype=bool\\nvalue=false\\n' "$v" ;;
          b) echo "$v" > '\(path("b"))'; printf 'frame=\\nclass=gap-inner\\n\\nfield=a\\ntype=bool\\nvalue=false\\n\\nfield=b\\ntype=bool\\nvalue=%s\\n' "$v" ;;
        esac
        """)
        let sheet = try sheet()
        sheet.open {}
        try await wait("the parts") { sheet.panel != nil && sheet.calls.isEmpty }
        let parts = try XCTUnwrap(sheet.panel?.parts)

        sheet.set(parts[0], to: "true")
        try await wait("the call of a") { self.log().contains("a") }
        sheet.set(parts[1], to: "true")
        try await wait("the answer of b") { self.log().contains("b") && sheet.calls.count == 1 }
        openGate()

        try await wait("the read after a") { self.log().last == "show" && sheet.calls.isEmpty }
        XCTAssertEqual(sheet.panel?.parts.map(\.value), ["true", "true"])
    }
}
