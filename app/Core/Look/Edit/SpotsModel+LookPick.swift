import Foundation

extension SpotsModel {
    public func pickLook(_ id: String) {
        asOnePress {
            guard isHubOpen, shownPage == .look, lookCard != id else { return }
            change(.fade) { pickLookCard(id) }
        }
    }

    public func pickSticker(_ id: String?, onCard: Bool) {
        asOnePress {
            guard isHubOpen, shownPage == .look else { return }
            change(.fade) {
                if !onCard, lookCard != nil { lookCard = nil }
                if lookSticker != id { lookSticker = id }
            }
        }
    }

    public func endLookPick() {
        asOnePress { change(.fade) { dropLookCard() } }
    }

    public func pickLookFrame(_ size: LookFrame) {
        asOnePress {
            guard lookCard != nil, lookFrame != size, lookFrames.contains(size) else { return }
            change(.fade) { lookFrame = size }
        }
    }

    func pickLookCard(_ id: String) {
        let next = lookCard == id ? nil : id
        if lookCard != next { lookCard = next }
        if lookSticker != nil { lookSticker = nil }
        takeFrames()
    }

    func dropLookCard() {
        if lookCard != nil { lookCard = nil }
        if lookSticker != nil { lookSticker = nil }
        takeFrames()
    }

    private func takeFrames() {
        let entry = lookCard.flatMap { entry($0) }
        let menu = entry.flatMap { actionMenu(on: Target(entry: $0, item: nil)) }
        let sheet = entry.flatMap { picked in opensLookSheet(picked) ? picked.id : nil }
        var frames = entry.map { sizes(of: $0).map(LookFrame.card) } ?? []
        if sheet != nil { frames.append(.sheet) }
        if menu != nil { frames.append(.menu) }
        if lookFrames != frames { lookFrames = frames }
        if lookMenu != menu { lookMenu = menu }
        let frame = entry.map { picked in LookFrame.card(visible.first { $0.id == picked.id }?.size ?? picked.size) }
        if lookFrame != frame { lookFrame = frame }
        takeLookSheet(sheet)
    }

    private func opensLookSheet(_ entry: Entry) -> Bool {
        entry.item == nil && entry.spot.mainAct == .sheet && !entry.spot.opensToKeys && runsByID[entry.id] != nil
    }

    private func takeLookSheet(_ id: String?) {
        guard lookSheet != id else { return }
        if let old = lookSheet, openSheetID != old { runsByID[old]?.close() }
        lookSheet = id
        if let id, openSheetID != id { runsByID[id]?.open { } }
    }

    func stepOutOfLook() -> Bool {
        if lookSticker != nil {
            lookSticker = nil
        } else if lookCard != nil {
            dropLookCard()
        } else {
            return false
        }
        return true
    }

    public var lookSize: SpotSize? {
        guard case .card(let size)? = lookFrame else { return nil }
        return size
    }
}
