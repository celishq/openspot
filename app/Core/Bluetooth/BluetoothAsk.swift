import Foundation

public struct BluetoothAsk: Equatable, Codable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case devices, read, write
    }

    public struct Write: Equatable, Codable, Sendable {
        public let characteristic: String
        public let value: String

        public init(characteristic: String, value: String) {
            self.characteristic = characteristic
            self.value = value
        }

        init?(_ word: String) {
            let parts = word.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, let characteristic = BluetoothAsk.characteristic(String(parts[0])), let value = BluetoothAsk.hex(String(parts[1])) else { return nil }
            self.init(characteristic: characteristic, value: value)
        }

        public var bytes: Data {
            var bytes = Data()
            var rest = Substring(value)
            while rest.count >= 2 {
                bytes.append(UInt8(rest.prefix(2), radix: 16) ?? 0)
                rest = rest.dropFirst(2)
            }
            return bytes
        }
    }

    public static let scanSeconds: TimeInterval = 3
    public static let scanLimit: TimeInterval = 30

    public var kind: Kind
    public var devices: [String]
    public var characteristics: [String]
    public var writes: [Write]
    public var services: [String]
    public var seconds: TimeInterval

    public init(kind: Kind, devices: [String] = [], characteristics: [String] = [], writes: [Write] = [], services: [String] = [], seconds: TimeInterval = BluetoothAsk.scanSeconds) {
        self.kind = kind
        self.devices = devices
        self.characteristics = characteristics
        self.writes = writes
        self.services = services
        self.seconds = seconds
    }

    public init?(data: Data) {
        guard let ask = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
        self = ask
    }

    public var data: Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    static func devices(_ word: String) -> [String]? {
        let ids = word.split(separator: ",", omittingEmptySubsequences: false).map { UUID(uuidString: String($0))?.uuidString }
        guard !ids.isEmpty, !ids.contains(nil) else { return nil }
        return ids.compactMap { $0 }
    }

    static func characteristic(_ word: String) -> String? {
        if [4, 8].contains(word.count), word.allSatisfy(\.isHexDigit) { return word.uppercased() }
        return UUID(uuidString: word)?.uuidString
    }

    static func hex(_ word: String) -> String? {
        guard !word.isEmpty, word.count.isMultiple(of: 2), word.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        return word.lowercased()
    }

    public static func hex(of bytes: Data) -> String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }
}
