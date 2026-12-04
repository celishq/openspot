import Foundation

struct BluetoothCalls {
    let mac: (any MacBluetooth)?

    func devices(_ ask: BluetoothAsk, _ form: PrintForm) -> CommandAPI.Work {
        CommandAnswer.work { [mac] in try form.text(of: try await Self.answer(ask, from: mac).devices) }
    }

    func values(_ ask: BluetoothAsk, _ form: PrintForm) -> CommandAPI.Work {
        { [mac] in
            do {
                let answer = try await Self.answer(ask, from: mac)
                let text = try form.text(of: answer.values)
                let silent = answer.silent
                guard !silent.isEmpty else { return CommandAnswer(output: text) }
                return CommandAnswer(output: text, errors: Self.line(silent: silent) + "\n", code: 1)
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
