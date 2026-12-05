import Foundation

public enum HandleCheck: Equatable, Sendable {
    case invalid
    case free(String)
    case taken(String)
    case unknown(String)

    public var canCreate: Bool {
        switch self {
        case .free, .unknown: true
        case .invalid, .taken: false
        }
    }

    public var remark: Remark {
        switch self {
        case .invalid: Remark("3 to 20 of a–z, 0–9, - and _", symbol: "info.circle")
        case .free: Remark("Available", symbol: "checkmark.circle.fill", tone: .good)
        case .taken: Remark("Taken. Pick another handle.", symbol: "xmark.circle.fill", tone: .bad)
        case .unknown: Remark("Can't check now. Openspot claims it once it can.", symbol: "icloud.slash")
        }
    }
}
