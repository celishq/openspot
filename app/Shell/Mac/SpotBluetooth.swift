import Foundation
import OpenspotCore

struct SpotBluetooth: MacBluetooth {
    static let capability = Capability(name: "bluetooth", idle: 30, limit: 90)

    func answer(_ ask: BluetoothAsk) async throws -> BluetoothAnswer {
        let request = try JSONEncoder().encode(ask)
        return try await SpotBlocking.run {
            let data = try Self.capability.call(request)
            return (try? JSONDecoder().decode(BluetoothAnswer.self, from: data))
                ?? BluetoothAnswer(fault: "The Bluetooth helper of Openspot gave an answer that Openspot cannot read. Run the call again.")
        }
    }

    static func serve() -> Never {
        let central = SpotBluetoothCentral()
        capability.serve { request in
            guard let ask = try? JSONDecoder().decode(BluetoothAsk.self, from: request) else {
                return encoded(BluetoothAnswer(fault: "Openspot sent its Bluetooth helper a call that it cannot read. Run the call again."))
            }
            return encoded(await central.answer(ask))
        }
    }

    private static func encoded(_ answer: BluetoothAnswer) -> Data {
        (try? JSONEncoder().encode(answer)) ?? Data()
    }
}
