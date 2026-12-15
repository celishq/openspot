import OpenspotCore

@MainActor
struct HubTileCard: Equatable {
    private struct Author: Equatable {
        let account: String?
        let chop: Chop?
    }

    let kind: HubListItem.Kind
    let size: SpotSize?
    let state: SpotState?
    private let author: Author?

    init(_ face: HubTileFace, in model: SpotsModel) {
        switch face.kind {
        case .spot(let spot):
            let entry = model.entry(face.id)
            kind = .spot(entry?.spot ?? spot)
            size = entry?.size ?? face.size
            state = entry?.state
            author = nil
        case .store:
            kind = face.kind
            size = face.card?.size ?? face.size
            state = face.card?.state
            author = nil
        case .page(.account):
            let book = model.settingsBook
            kind = face.kind
            size = nil
            state = nil
            author = Author(account: book.account?.signedIn == true ? book.account?.id : nil, chop: book.author?.chop)
        case .page, .row:
            kind = face.kind
            size = nil
            state = nil
            author = nil
        }
    }
}
