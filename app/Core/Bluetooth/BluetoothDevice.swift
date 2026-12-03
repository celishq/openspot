import Foundation

public struct BluetoothDevice: Equatable, Codable, Sendable, PrintedRecord {
    public let id: String
    public let name: String?
    public let signal: Int?

    public init(id: String, name: String?, signal: Int?) {
        self.id = id
        self.name = name
        self.signal = signal
    }

    var blocks: [[(String, String?)]] {
        [[("item", id), ("title", name ?? id), ("signal", signal.map(String.init))]]
    }
}
