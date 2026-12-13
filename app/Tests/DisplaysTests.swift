import XCTest
@testable import OpenspotCore

@MainActor
final class DisplaysTests: XCTestCase {
    private final class Mac: MacDisplays, @unchecked Sendable {
        var lit: [MacDisplay] = [MacDisplay(id: 1, name: "Built-in Retina Display"), MacDisplay(id: 3, name: "Studio Display")]
        var turns: [String] = []
        var refuses = false
        var lingers = false
        var returns = true

        func active() -> [MacDisplay] { lit }

        func turn(_ id: UInt32, on: Bool) -> Bool {
            turns.append("\(id) \(on ? "on" : "off")")
            guard !refuses else { return false }
            if on, returns, !lit.contains(where: { $0.id == id }) { lit.append(MacDisplay(id: id, name: "Display \(id)")) }
            if !on, !lingers { lit.removeAll { $0.id == id } }
            return true
        }
    }

    private let mac = Mac()
    private let clock = FakeClock()
    private var file: URL!

    override func setUpWithError() throws {
        file = try temporaryFolder().appendingPathComponent("displays.json")
    }

    private var displays: Displays {
        Displays(mac: mac, file: file, clock: clock.value)
    }

    private var rows: [String] {
        displays.read().map { "\($0.id) \($0.name) \($0.isOn ? "on" : "off")" }
    }

    func testADisplayTurnedOffStaysInTheListThoughTheMacNoLongerListsIt() throws {
        try displays.turnOff(3)

        XCTAssertEqual(mac.turns, ["3 off"])
        XCTAssertEqual(mac.lit.map(\.id), [1])
        XCTAssertEqual(rows, ["1 Built-in Retina Display on", "3 Studio Display off"])
    }

    func testTheLastDisplayThatIsOnStaysOn() throws {
        try displays.turnOff(3)

        XCTAssertThrowsError(try displays.turnOff(1)) {
            XCTAssertEqual(($0 as? SpotError)?.reason, "Built-in Retina Display is the only display that is on, so it stays on.")
        }
        XCTAssertEqual(mac.turns, ["3 off"])
    }

    func testADisplayThatTheMacStillListsRightAfterItsTurnOffCountsAsOff() throws {
        mac.lingers = true

        try displays.turnOff(3)

        XCTAssertEqual(rows, ["1 Built-in Retina Display on", "3 Studio Display off"])
        XCTAssertThrowsError(try displays.turnOff(1))
    }

    func testADisplayThatCameBackByItselfIsOnAgainOnceTheListHasSettled() throws {
        try displays.turnOff(3)
        mac.lit.append(MacDisplay(id: 3, name: "Studio Display"))

        clock.advance(by: Displays.settle + 1)

        XCTAssertEqual(rows, ["1 Built-in Retina Display on", "3 Studio Display on"])
    }

    func testTurnOnBringsBackADisplayOnRecordAndTheRecordClearsWhenItIsSeen() throws {
        try displays.turnOff(3)
        clock.advance(by: Displays.settle + 1)

        try displays.turnOn(3)

        XCTAssertEqual(mac.turns, ["3 off", "3 on"])
        XCTAssertEqual(displays.read().map(\.isOn), [true, true])
    }

    func testATurnOnThatTheMacRefusesKeepsTheDisplayOnRecord() throws {
        try displays.turnOff(3)
        mac.refuses = true

        XCTAssertThrowsError(try displays.turnOn(3))

        XCTAssertEqual(rows, ["1 Built-in Retina Display on", "3 Studio Display off"])
    }

    func testAnUnknownIdIsAFaultThatNamesTheList() {
        XCTAssertThrowsError(try displays.turnOff(9)) {
            XCTAssertEqual(($0 as? SpotError)?.reason, "No display has the id 9. Run `openspot display list` for the ids.")
        }
    }

    func testRestoreTurnsEachRecordedDisplayOnAndForgetsOnlyTheOnesSeenBack() async throws {
        try displays.turnOff(3)
        clock.advance(by: Displays.settle + 1)

        displays.restore()

        XCTAssertEqual(mac.turns, ["3 off", "3 on"])
        XCTAssertEqual(rows, ["1 Built-in Retina Display on", "3 Display 3 on"])
    }

    func testRestoreKeepsOnRecordADisplayThatDidNotComeBack() throws {
        try displays.turnOff(3)
        mac.returns = false
        clock.advance(by: Displays.settle + 1)

        displays.restore()

        XCTAssertEqual(mac.turns, ["3 off", "3 on"])
        XCTAssertEqual(displays.read().map(\.isOn), [true, false])
    }
}
