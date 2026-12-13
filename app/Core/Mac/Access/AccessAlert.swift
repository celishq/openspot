import Foundation

public struct AccessAlert: Equatable, Sendable {
    public let title: String
    public let message: String
    public let allow: String

    init(_ grant: AccessGrant) {
        let left = grant.steps.filter { !grant.done.contains($0) }
        let step = left.first
        title = step.map { grant.reason(of: $0).trimmingCharacters(in: CharacterSet(charactersIn: ".")) } ?? grant.question
        let how = left.count == 1 && step?.opensSettings == true
            ? "turn on Openspot in System Settings › \(step?.place ?? "")"
            : "allow \(left.map(\.title).joined(separator: ", then "))"
        message = step == nil ? "" : "To do this, \(how)."
        allow = grant.allow
    }
}
