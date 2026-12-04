import Foundation
import OpenspotCore

struct SpotBluetooth: MacBluetooth {
    static let capability = Capability(name: "bluetooth", idle: 30, limit: 90)

    func answer(_ ask: BluetoothAsk) async throws -> BluetoothAnswer {
        try await SpotBlocking.run { BluetoothAnswer(data: try Self.capability.call(ask.data)) }
    }

    static func serve() -> Never {
        let central = SpotBluetoothCentral()
        capability.serve { request in
            guard let ask = BluetoothAsk(data: request) else { return BluetoothAnswer(fault: "Openspot sent its Bluetooth helper a call that it cannot read. Run the call again.").data }
            return await central.answer(ask).data
        }
    }
}
