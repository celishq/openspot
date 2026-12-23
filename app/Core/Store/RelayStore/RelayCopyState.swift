import Foundation

enum RelayCopyState: Equatable, Sendable {
    case missing
    case kept(Date)
    case failed(ServerFault)
}
