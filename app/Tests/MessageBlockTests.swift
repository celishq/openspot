import XCTest
@testable import OpenspotCore

@MainActor
final class MessageBlockTests: XCTestCase {
    func testTogglingASpotSendsTheOtherValue() {
        let cases: [(state: SpotState, block: String)] = [
            (SpotState(title: "Focus", on: false, control: "focus"), "call=1\ntoken=t\narg=focus\ninput.openspot.value=true\n\n"),
            (SpotState(title: "Wi-Fi", on: true, control: "wifi"), "call=1\ntoken=t\narg=wifi\ninput.openspot.value=false\n\n")
        ]

        for (state, block) in cases {
            XCTAssertEqual(SpotRun.toggling(state).block(id: 1, token: "t"), block, state.title)
        }
    }

    func testTheCommandOfAManifestSendsItsOwnID() throws {
        let offer = try XCTUnwrap(Manifest(text: "[actions.add]\ntitle = 'Add'", folder: "/spots").actions.first)
        XCTAssertEqual(CommandAction.command(offer).callName, "add")
    }

    func testASliderLevelIsSentAsARoundedNumber() {
        XCTAssertEqual(SpotRun.level(69.6, of: "volume").block(id: 1, token: "t"), "call=1\ntoken=t\narg=volume\ninput.openspot.value=70\n\n")
    }

    func testAPressWithNoItemSendsOnlyItsHandler() {
        XCTAssertEqual(Message(ScriptEntry.press.name).block(id: 1, token: "t"), "call=1\ntoken=t\narg=press\n\n")
    }

    func testAListItemCallsPressWithItsRunAsTheItem() {
        XCTAssertEqual(ScriptEntry.press.message(["3600"]).block(id: 1, token: "t"), "call=1\ntoken=t\narg=press\ninput.openspot.item=3600\n\n")
    }

    func testASearchHasNoArgumentsAndItsTextGoesOnStdinWithEachForm() {
        let rep = SearchQuery(text: "rep", layouts: [])
        let safari = SearchQuery(text: "сафари", layouts: [])
        XCTAssertEqual(ShowEvent.typed(rep.text, inSheet: false).message(search: rep).text, "input.openspot.query=rep\n")
        XCTAssertEqual(ShowEvent.typed(safari.text, inSheet: false).message(search: safari).text, "input.openspot.query=сафари\ninput.openspot.alt=safari\n")
    }
}
