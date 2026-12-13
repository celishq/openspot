import Foundation
import os
import Synchronization

public final class UnknownKeyLog: Sendable {
    public static let shared = UnknownKeyLog()
    static let limit = 1_024

    private let told = Mutex<[String: [String]]>([:])
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "openspot", category: "spots")

    func tell(_ keys: [String], of spot: String, in place: String = "its spot.toml") {
        let new = told.withLock { told -> [String] in
            let known = told[spot] ?? []
            let new = keys.filter { !known.contains($0) }
            guard !new.isEmpty, told.count < Self.limit || told[spot] != nil else { return [] }
            told[spot] = known + new
            return new
        }
        for key in new {
            logger.notice("\(spot, privacy: .public) has an unknown key in \(place, privacy: .public): \(key, privacy: .public). Openspot skips it.")
        }
    }

    public func told(of spot: String) -> [String] {
        told.withLock { $0[spot] ?? [] }
    }
}
