import Foundation

public enum HubAct: Equatable, Sendable {
    case getting
    case publishing
    case removing
    case judging(StoreVerdict)

    public var title: String {
        switch self {
        case .getting: "Getting"
        case .publishing: "Publishing"
        case .removing: "Removing"
        case .judging(let verdict): verdict.actingTitle
        }
    }
}
