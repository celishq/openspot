import Foundation

public enum ManageOffer: Equatable, Sendable {
    case get
    case installing
    case openInLibrary
    case update
    case allow(String)
    case panel(ManagePanelAct)

    public var title: String {
        switch self {
        case .get: "Get"
        case .installing: "Getting"
        case .openInLibrary: "Open in Library"
        case .update: "Update"
        case .allow(let title): title
        case .panel(let act): act.title
        }
    }
}
