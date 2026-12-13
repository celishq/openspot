import Foundation

public enum RelayCopyState: Equatable, Sendable {
    case missing
    case kept(Date)
    case failed(StoreFault)
}
