import Foundation

public struct FormSession {
    enum WayBack {
        case stay
        case sheet
        case page
    }

    public let id = UUID()
    public var draft: FormDraft
    public let entry: SpotsModel.Entry
    public let action: CommandAction
    public let item: SpotItem?
    let back: WayBack
    var page: FlowSheet?

    public var route: String? {
        back == .page ? page?.route : nil
    }
}
