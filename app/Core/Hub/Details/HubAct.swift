import Foundation

public enum HubAct: Equatable, Sendable {
    case getting
    case publishing
    case judging(StoreVerdict)

    public var title: String {
        switch self {
        case .getting: "Getting"
        case .publishing: "Publishing"
        case .judging(let verdict): verdict.actingTitle
        }
    }
}
