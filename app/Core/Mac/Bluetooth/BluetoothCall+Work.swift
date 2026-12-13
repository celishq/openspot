import Foundation

extension BluetoothCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let mac = context.mac.bluetooth
        do {
            switch self {
            case .devices(let services, let seconds, let form):
                return Self.devices(mac, BluetoothAsk(kind: .devices, services: try services.map(Self.characteristic), seconds: try Self.seconds(seconds)), form)
            case .read(let devices, let characteristics, let form):
                return Self.values(mac, BluetoothAsk(kind: .read, devices: try Self.devices(devices), characteristics: try characteristics.map(Self.characteristic)), form)
            case .write(let devices, let writes, let form):
                return Self.values(mac, BluetoothAsk(kind: .write, devices: try Self.devices(devices), writes: try writes.map(Self.write)), form)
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

    private static func devices(_ mac: (any MacBluetooth)?, _ ask: BluetoothAsk, _ form: PrintForm) -> CommandAPI.Work {
        CommandAnswer.work { try form.text(of: try await answer(ask, from: mac).devices) }
    }

    private static func values(_ mac: (any MacBluetooth)?, _ ask: BluetoothAsk, _ form: PrintForm) -> CommandAPI.Work {
        {
            do {
                let answer = try await answer(ask, from: mac)
                let text = try form.text(of: answer.values)
                let silent = answer.silent
                guard !silent.isEmpty else { return CommandAnswer(output: text) }
                return CommandAnswer(output: text, errors: line(silent: silent) + "\n", code: 1)
            } catch {
                return CommandAnswer(failure: error)
            }
        }
    }

    private static func answer(_ ask: BluetoothAsk, from mac: (any MacBluetooth)?) async throws -> BluetoothAnswer {
        let answer = try await Mac.part(mac, "Bluetooth").answer(ask)
        if let fault = answer.fault { throw SpotError.fault(fault) }
        return answer
    }

    private static func line(silent: [String]) -> String {
        let names = silent.count > 1 ? silent.dropLast().joined(separator: ", ") + " and " + silent[silent.count - 1] : silent[0]
        return "\(names) gave no answer. Check that it has power and is near the Mac, then run the call again."
    }
}
