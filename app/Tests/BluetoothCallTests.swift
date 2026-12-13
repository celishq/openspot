import XCTest
@testable import OpenspotCore

final class BluetoothCallTests: XCTestCase {
    private final class Bluetooth: MacBluetooth, @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [BluetoothAsk] = []
        var answer = BluetoothAnswer()

        var asks: [BluetoothAsk] { lock.withLock { kept } }

        func answer(_ ask: BluetoothAsk) async throws -> BluetoothAnswer {
            lock.withLock { kept.append(ask) }
            return answer
        }
    }

    private static let left = "867F4A51-4291-28FF-1E13-7417F6DBC2E8"
    private static let right = "5447BF8A-2C06-F7A8-D6E8-85772FE2A32A"
    private static let power = "932C32BD-0002-47A2-835A-A8D455B859DD"

    private var client: TestClient!
    private var socket: CommandSocket?
    private let bluetooth = Bluetooth()

    override func setUpWithError() throws {
        client = try TestClient()
        socket = CommandSocket(folder: client.config, api: CommandAPI(mac: Mac(bluetooth: bluetooth), places: .test(["OPENSPOT_CONFIG": client.config.path])))
    }

    override func tearDownWithError() throws {
        socket?.close()
        client.remove()
    }

    func testReadAsksForEachCharacteristicOfEachDeviceAndPrintsABlockForEachValue() throws {
        bluetooth.answer = BluetoothAnswer(values: [
            BluetoothValue(device: Self.left, characteristic: Self.power, value: "01"),
            BluetoothValue(device: Self.right, characteristic: Self.power, value: "00")
        ])

        let answer = try client.run(["bluetooth", "read", "\(Self.left.lowercased()),\(Self.right)", Self.power.lowercased()])

        XCTAssertEqual(bluetooth.asks, [BluetoothAsk(kind: .read, devices: [Self.left, Self.right], characteristics: [Self.power])])
        XCTAssertEqual(answer.output, """
        item=\(Self.left)/\(Self.power)
        device=\(Self.left)
        characteristic=\(Self.power)
        value=01

        item=\(Self.right)/\(Self.power)
        device=\(Self.right)
        characteristic=\(Self.power)
        value=00


        """)
        XCTAssertEqual(answer.code, 0)
    }

    func testADeviceThatGivesNoAnswerGetsAFailureLineAndTheCallEndsWithCodeOne() throws {
        bluetooth.answer = BluetoothAnswer(values: [
            BluetoothValue(device: Self.left, characteristic: Self.power, value: "01"),
            BluetoothValue(device: Self.right, characteristic: Self.power, failure: "It did not connect in 8 seconds.")
        ])

        let answer = try client.run(["bluetooth", "read", "\(Self.left),\(Self.right)", Self.power])

        XCTAssertTrue(answer.output.contains("value=01\n"))
        XCTAssertTrue(answer.output.contains("failure=It did not connect in 8 seconds.\n"))
        XCTAssertEqual(answer.errors, "\(Self.right) gave no answer. Check that it has power and is near the Mac, then run the call again.\n")
        XCTAssertEqual(answer.code, 1)
    }

    func testWriteSendsTheBytesOfEachCharacteristicInOrder() throws {
        bluetooth.answer = BluetoothAnswer(values: [BluetoothValue(device: Self.left, characteristic: Self.power, value: "01")])

        let answer = try client.run(["bluetooth", "write", Self.left, "\(Self.power)=01", "2A19=FF0a"])

        XCTAssertEqual(bluetooth.asks, [BluetoothAsk(kind: .write, devices: [Self.left], writes: [.init(characteristic: Self.power, value: "01"), .init(characteristic: "2A19", value: "ff0a")])])
        XCTAssertEqual(bluetooth.asks.first?.writes.last?.bytes, Data([0xff, 0x0a]))
        XCTAssertEqual(answer.code, 0)
    }

    func testDevicesPrintsARowForEachDeviceInReach() throws {
        bluetooth.answer = BluetoothAnswer(devices: [BluetoothDevice(id: Self.left, name: "Hue Play", signal: -60), BluetoothDevice(id: Self.right, name: nil, signal: nil)])

        let answer = try client.run(["bluetooth", "devices", "--service", "fe0f", "--for", "5"])

        XCTAssertEqual(bluetooth.asks, [BluetoothAsk(kind: .devices, services: ["FE0F"], seconds: 5)])
        XCTAssertEqual(answer.output, "item=\(Self.left)\ntitle=Hue Play\nsignal=-60\n\nitem=\(Self.right)\ntitle=\(Self.right)\n\n")
    }

    func testAFaultOfTheHelperIsTheLineOfTheCall() throws {
        bluetooth.answer = BluetoothAnswer(fault: "Bluetooth is off. Turn it on in Control Center, then run the call again.")

        let answer = try client.run(["bluetooth", "read", Self.left, Self.power])

        XCTAssertEqual(answer.errors, "Bluetooth is off. Turn it on in Control Center, then run the call again.\n")
        XCTAssertEqual(answer.code, 1)
    }

    func testWordsThatAreNoIdOrNoHexFailWithALineThatNamesTheWord() throws {
        let faults = [
            (["read", "lamp", Self.power], "lamp is not the id of a device. Run `openspot bluetooth devices` for the ids, and put a comma between two.\n"),
            (["read", Self.left, "power"], "power is not a characteristic. Write its UUID, or its short form of 4 or 8 hex digits, such as 2A19.\n"),
            (["write", Self.left, "\(Self.power)=0"], "\(Self.power)=0 is not a write. Write <characteristic>=<hex>, with two hex digits for each byte, such as 2A19=01.\n"),
            (["write", Self.left, "\(Self.power)=zz"], "\(Self.power)=zz is not a write. Write <characteristic>=<hex>, with two hex digits for each byte, such as 2A19=01.\n"),
            (["devices", "--for", "90"], "--for takes the seconds to look, 30 at most, such as --for 5.\n")
        ]
        for (words, line) in faults {
            let answer = try client.run(["bluetooth"] + words)
            XCTAssertEqual(answer.code, 1, words.joined(separator: " "))
            XCTAssertEqual(answer.errors, line)
        }
        XCTAssertEqual(try client.run(["bluetooth", "read", Self.left]).code, 2)
        XCTAssertEqual(bluetooth.asks, [])
    }

    func testAnAskAndAnAnswerCrossTheHelperLinkUnchanged() {
        let ask = BluetoothAsk(kind: .write, devices: [Self.left], writes: [.init(characteristic: Self.power, value: "00")], services: ["FE0F"], seconds: 4)
        let answer = BluetoothAnswer(devices: [BluetoothDevice(id: Self.left, name: "Hue", signal: -40)], values: [BluetoothValue(device: Self.left, characteristic: Self.power, failure: "late")])

        XCTAssertEqual(BluetoothAsk(data: ask.data), ask)
        XCTAssertEqual(BluetoothAnswer(data: answer.data), answer)
        XCTAssertNotNil(BluetoothAnswer(data: Data("no".utf8)).fault)
    }

    func testAWriteTurnsItsHexIntoItsBytes() throws {
        let write = try XCTUnwrap(BluetoothAsk.Write("2A19=0aFF"))

        XCTAssertEqual(write.value, "0aff")
        XCTAssertEqual(write.bytes, Data([0x0a, 0xff]))
        XCTAssertEqual(write.bytes.hex, "0aff")
    }
}
