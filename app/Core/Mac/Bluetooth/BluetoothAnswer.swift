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

    var silent: [String] {
        var seen = Set<String>()
        return values.filter { $0.failure != nil }.map(\.device).filter { seen.insert($0).inserted }
    }
}
