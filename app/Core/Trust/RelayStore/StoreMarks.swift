import Foundation

public struct StoreMarks: Equatable, Sendable {
    var stamps: [RelayStore: Date] = [:]
    var failures: [RelayStore: StoreFault] = [:]
}
