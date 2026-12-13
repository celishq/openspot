import Foundation

public struct AccessAlert: Equatable, Sendable {
    public let title: String
    public let message: String
    public let allow: String

    init(_ grant: AccessGrant) {
        title = grant.question
        message = grant.message
        allow = grant.allow
    }
}
