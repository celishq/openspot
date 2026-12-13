import XCTest
@testable import OpenspotCore

@MainActor
final class StayingPickTests: PanelCase {
    private func openHolds() async throws {
        try script("holds", toml: "title = 'Holds'\nstay = true", """
        sheet() { printf 'item=hold\\ntitle=Hold\\n\\nitem=back\\ntitle=Back\\nclose=false\\n'; }
        serve() {
          case "$input" in
            *input.openspot.item=hold*) printf '%s\\n---\\ncall=%s\\n---\\nframe=\\ndetail=On\\n---\\n' "$(sheet)" "$call" ;;
            *) printf 'call=%s\\n---\\n%s\\n---\\nend=%s\\n---\\n' "$call" "$(sheet)" "$call" ;;
          esac
        }
        call=
        input=
        while IFS= read -r line; do
          case $line in
            call=*) call=${line#call=}; input= ;;
            '') [ -z "$call" ] || serve; call= ;;
            *) input="$input$line
        " ;;
          esac
        done
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("holds", moving: true)
        try await wait("the open holds") { self.model.openSheetID == "holds" && self.model.transition.phase == .open && self.titles == ["Hold", "Back"] }
    }

    func testAPickOfASpotThatRunsOnceClosesThePanelWhenItEndsNotAtItsFirstFrame() async throws {
        let f = folder.path
        try script("once", toml: "title = 'Once'", """
        case "$1" in
          press)
            printf 'frame=\\ndetail=Working\\n---\\n'
            : > '\(f)/printed'
            until [ -f '\(f)/go' ]; do /bin/sleep 0.05; done
            ;;
          *) printf 'item=hold\\ntitle=Hold\\n' ;;
        esac
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("once", moving: true)
        try await wait("the open sheet") { self.model.openSheetID == "once" && self.model.transition.phase == .open && self.titles == ["Hold"] }
        let entry = try XCTUnwrap(model.openEntry)

        model.pick(try XCTUnwrap(model.openItems?.shown.first), of: entry)
        try await wait("the first frame") { FileManager.default.fileExists(atPath: f + "/printed") }
        XCTAssertEqual(host.dismissals, 0)
        FileManager.default.createFile(atPath: f + "/go", contents: Data())

        try await wait("the close") { self.host.dismissals == 1 }
    }

    func testAPickWhoseCallKeepsRunningClosesThePanel() async throws {
        try await openHolds()
        let entry = try XCTUnwrap(model.openEntry)
        let hold = try XCTUnwrap(model.openItems?.shown.first { $0.run == "hold" })

        model.pick(hold, of: entry)

        try await wait("the close") { self.host.dismissals == 1 }
    }
}
