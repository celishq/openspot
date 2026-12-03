import Foundation

public struct BluetoothAnswer: Equatable, Codable, Sendable {
    public var fault: String?
    public var devices: [BluetoothDevice]
    public var values: [BluetoothValue]

    public init(fault: String? = nil, devices: [BluetoothDevice] = [], values: [BluetoothValue] = []) {
        self.fault = fault
        self.devices = devices
        self.values = values
    }

    public init(data: Data) {
        self = (try? JSONDecoder().decode(Self.self, from: data)) ?? Self(fault: "The Bluetooth helper of Openspot gave an answer that Openspot cannot read. Run the call again.")
    }

    public var data: Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    var silent: [String] {
        var seen = Set<String>()
        return values.filter { $0.failure != nil }.map(\.device).filter { seen.insert($0).inserted }
    }
}
