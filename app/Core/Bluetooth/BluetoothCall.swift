import Foundation

enum BluetoothCall: NounCall {
    case devices(services: [String], seconds: String?, PrintForm)
    case read(devices: String, characteristics: [String], PrintForm)
    case write(devices: String, writes: [String], PrintForm)

    private static let read = "read a Bluetooth device"

    static let noun = CommandNoun("bluetooth", group: .mac, guide: "bluetooth", verbs: [
        CommandVerb(
            "devices", "[--service uuid]... [--for seconds] [--json]",
            "Prints each Bluetooth LE device in reach as a row, with its id and its signal. It looks for 3 seconds, or the seconds of --for. --service keeps only the devices that advertise the service.",
            rule: CallRule(use: .bluetooth, used: read, flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.devices(services: fit.values("--service"), seconds: fit.value("--for"), fit.form)
        },
        CommandVerb(
            "read", "[--json] <devices> <characteristic>...",
            "Prints the value of each characteristic of each device as hex, one block each. Devices are ids with a comma between them. A device that gives no answer gets a failure line, and the call ends with code 1.",
            rule: CallRule(use: .bluetooth, used: read, flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, let first = fit.rest.first, fit.rest.count > 1 else { return nil }
            return Self.read(devices: first, characteristics: Array(fit.rest.dropFirst()), fit.form)
        },
        CommandVerb(
            "write", "[--json] <devices> <characteristic>=<hex>...",
            "Writes the bytes to each characteristic of each device, in order, and waits until the device confirms each. It prints one block for each write.",
            rule: CallRule(use: .bluetooth, used: "wrote to a Bluetooth device", inShow: .changes("changes a Bluetooth device"), flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, let first = fit.rest.first, fit.rest.count > 1 else { return nil }
            return Self.write(devices: first, writes: Array(fit.rest.dropFirst()), fit.form)
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        let calls = BluetoothCalls(mac: context.mac.bluetooth)
        do {
            switch self {
            case .devices(let services, let seconds, let form):
                return calls.devices(BluetoothAsk(kind: .devices, services: try services.map(Self.characteristic), seconds: try Self.seconds(seconds)), form)
            case .read(let devices, let characteristics, let form):
                return calls.values(BluetoothAsk(kind: .read, devices: try Self.devices(devices), characteristics: try characteristics.map(Self.characteristic)), form)
            case .write(let devices, let writes, let form):
                return calls.values(BluetoothAsk(kind: .write, devices: try Self.devices(devices), writes: try writes.map(Self.write)), form)
            }
        } catch {
            return { CommandAnswer(failure: error) }
        }
    }

    private static func devices(_ word: String) throws -> [String] {
        guard let devices = BluetoothAsk.devices(word) else {
            throw SpotError.fault("\(word) is not the id of a device. Run `openspot bluetooth devices` for the ids, and put a comma between two.")
        }
        return devices
    }

    private static func characteristic(_ word: String) throws -> String {
        guard let characteristic = BluetoothAsk.characteristic(word) else {
            throw SpotError.fault("\(word) is not a characteristic. Write its UUID, or its short form of 4 or 8 hex digits, such as 2A19.")
        }
        return characteristic
    }

    private static func write(_ word: String) throws -> BluetoothAsk.Write {
        guard let write = BluetoothAsk.Write(word) else {
            throw SpotError.fault("\(word) is not a write. Write <characteristic>=<hex>, with two hex digits for each byte, such as 2A19=01.")
        }
        return write
    }

    private static func seconds(_ word: String?) throws -> TimeInterval {
        guard let word else { return BluetoothAsk.scanSeconds }
        guard let seconds = TimeInterval(word), seconds > 0, seconds <= BluetoothAsk.scanLimit else {
            throw SpotError.fault("--for takes the seconds to look, \(Int(BluetoothAsk.scanLimit)) at most, such as --for 5.")
        }
        return seconds
    }
}
