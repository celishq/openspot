import Foundation

public struct DisplayState: Equatable, Sendable, PrintedRecord {
    public let id: UInt32
    public let name: String
    public let isOn: Bool

    var blocks: [[(String, String?)]] {
        [[("item", String(id)), ("title", name), ("state", isOn ? "on" : "off")]]
    }

    private enum Key: String, CodingKey {
        case id, name, state
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Key.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(isOn ? "on" : "off", forKey: .state)
    }
}
