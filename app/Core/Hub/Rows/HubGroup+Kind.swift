import Foundation

extension HubGroup {
    public enum Kind: Hashable, Sendable {
        case needsYou
        case updates
        case all
        case place(HubPlace.Group)
        case location(HubLocation)
        case published(PublishState.Group)
        case featured
        case new
        case rest(isAlone: Bool)
        case store(id: String, name: String)
        case pages(Int)
        case settings

        public var title: String {
            switch self {
            case .needsYou: "Needs You"
            case .updates: "Updates"
            case .all, .pages: ""
            case .place(let place): place.title
            case .location(let location): location.title
            case .published(let state): state.title
            case .featured: "Featured"
            case .new: "New"
            case .rest(let isAlone): isAlone ? "All" : "More"
            case .store(_, let name): name
            case .settings: "Settings"
            }
        }

        public var note: String? {
            self == .place(.search) ? "These spots have no card for the panel" : nil
        }
    }
}
