import Foundation

public struct AccessAlert: Equatable, Sendable {
    public let title: String
    public let message: String
    public let allow: String

    init(_ grant: AccessGrant) {
        let left = grant.steps.filter { !grant.done.contains($0) }
        let step = left.first
        title = "\(grant.name ?? MacAccess.names(grant.steps)) needs your OK"
        let how = left.count == 1
            ? "macOS asks you to turn on Openspot in System Settings › \(step?.place ?? "")."
            : "macOS asks you for \(left.map(\.title).joined(separator: ", then ")), one at a time."
        message = (step.map(grant.why(of:)).map { $0 + "\n\n" } ?? "") + how
        allow = step?.needsRestart == true ? "Restart Openspot" : "Allow access"
    }
}
