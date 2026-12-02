import Foundation

public enum PartColor: Hashable, Sendable {
    case accent
    case good
    case warn
    case bad
    case hex(UInt32)

    public init?(text: String) {
        switch text {
        case "accent": self = .accent
        case "good": self = .good
        case "warn": self = .warn
        case "bad": self = .bad
        default:
            guard text.count == 7, text.first == "#", text.dropFirst().allSatisfy(\.isHexDigit), let value = UInt32(text.dropFirst(), radix: 16) else { return nil }
            self = .hex(value)
        }
    }

    public init(tone: MetricValue.Tone) {
        switch tone {
        case .good: self = .good
        case .warn: self = .warn
        case .bad: self = .bad
        }
    }

    static func list(_ line: String?) -> [PartColor?] {
        TextBlock.points(in: line).map(PartColor.init(text:))
    }
}
