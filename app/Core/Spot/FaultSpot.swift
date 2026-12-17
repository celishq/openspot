import Foundation

public struct FaultSpot: Equatable, Sendable {
    public static let fileID = "openspot/faults"

    public let file: URL
    public let name: String
    public let faults: [String]

    public init(file: URL, name: String, faults: [String]) {
        self.file = file
        self.name = name
        self.faults = faults
    }
}
