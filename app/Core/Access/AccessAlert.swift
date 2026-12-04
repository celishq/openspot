import Foundation

public struct AccessAlert: Equatable, Sendable {
    public let title: String
    public let message: String
    public let allow: String

    init(_ grant: AccessGrant) {
        let left = grant.steps.filter { !grant.done.contains($0) }
        let step = left.first
        title = grant.question
        let how = left.count > 1
            ? "You’ll be asked for \(left.map(\.title).joined(separator: ", then "))."
            : step?.opensSettings == true ? "Turn on Openspot in System Settings › \(step?.place ?? "")." : nil
        message = [step.map(grant.why(of:)), how].compactMap { $0 }.joined(separator: "\n\n")
        allow = step?.needsRestart == true ? "Quit & Reopen" : "Allow"
    }
}
