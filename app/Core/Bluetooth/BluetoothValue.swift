import Foundation

public struct BluetoothValue: Equatable, Codable, Sendable, PrintedRecord {
    public let device: String
    public let characteristic: String
    public let value: String?
    public let failure: String?

    public init(device: String, characteristic: String, value: String? = nil, failure: String? = nil) {
        self.device = device
        self.characteristic = characteristic
        self.value = value
        self.failure = failure
    }

    var blocks: [[(String, String?)]] {
        [[("item", "\(device)/\(characteristic)"), ("device", device), ("characteristic", characteristic), ("value", value), ("failure", failure)]]
    }
}
