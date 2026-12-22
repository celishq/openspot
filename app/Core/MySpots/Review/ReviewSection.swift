import Foundation

public enum ReviewSection: String, Equatable, Sendable {
    case needs = "Needs"
    case runsOn = "Runs on"
    case uses = "Uses"
    case permissions = "Permissions"
    case sendsTo = "Sends to"
    case authorizes = "Authorizes as you to"
    case draws = "Draws"
    case binds = "Binds"
    case canAlso = "Also does"
    case runs = "Runs by itself"
    case files = "Files"
    case level = "Level"

    static let confirmed: [Self] = [.runsOn, .uses, .authorizes, .binds, .canAlso, .runs]
    static let reach: [Self] = [.needs, .runsOn]
    static let powers: [Self] = [.uses, .permissions, .authorizes, .draws, .binds, .canAlso, .runs]
}
