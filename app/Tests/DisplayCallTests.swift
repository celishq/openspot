import XCTest
@testable import OpenspotCore

final class DisplayCallTests: XCTestCase {
    private final class Displays: MacDisplays, @unchecked Sendable {
        private let lock = NSLock()
        private var lit = [MacDisplay(id: 1, name: "Built-in Retina Display"), MacDisplay(id: 3, name: "Studio Display")]
        private var kept: [String] = []

        var turns: [String] { lock.withLock { kept } }

        func active() -> [MacDisplay] {
            lock.withLock { lit }
        }

        func turn(_ id: UInt32, on: Bool) -> Bool {
            lock.withLock {
                kept.append("\(id) \(on ? "on" : "off")")
                if on, !lit.contains(where: { $0.id == id }) { lit.append(MacDisplay(id: id, name: "Display \(id)")) }
                if !on { lit.removeAll { $0.id == id } }
            }
            return true
        }
    }

    private var client: TestClient!
    private var socket: CommandSocket?
    private let displays = Displays()

    override func setUpWithError() throws {
        client = try TestClient(beside: Bundle(for: Self.self))
        socket = CommandSocket(folder: client.config, api: CommandAPI(mac: Mac(displays: displays), places: .test(["OPENSPOT_CONFIG": client.config.path])))
    }

    override func tearDownWithError() throws {
        socket?.close()
        client.remove()
    }

    func testListPrintsEachDisplayAndOffAndOnTurnOneByItsId() async throws {
        XCTAssertEqual(try client.run(["display", "list"]).output, "item=1\ntitle=Built-in Retina Display\nstate=on\n\nitem=3\ntitle=Studio Display\nstate=on\n\n")

        XCTAssertEqual(try client.run(["display", "off", "3"]).code, 0)
        XCTAssertEqual(try client.run(["display", "list"]).output, "item=1\ntitle=Built-in Retina Display\nstate=on\n\nitem=3\ntitle=Studio Display\nstate=off\n\n")
        XCTAssertEqual(try client.run(["display", "on", "3"]).code, 0)

        XCTAssertEqual(displays.turns, ["3 off", "3 on"])
    }

    func testTheLastDisplayThatIsOnStaysOn() async throws {
        _ = try client.run(["display", "off", "3"])

        let answer = try client.run(["display", "off", "1"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "Built-in Retina Display is the only display that is on, so it stays on.\n")
        XCTAssertEqual(displays.turns, ["3 off"])
    }

    func testAWordThatIsNoIdFailsWithALineThatNamesTheList() async throws {
        let answer = try client.run(["display", "off", "studio"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "No display has the id studio. Run `openspot display list` for the ids.\n")
        XCTAssertEqual(displays.turns, [])
    }
}
