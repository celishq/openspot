import Foundation

public struct SpotSheetCard {
    public let id: String
    public let placement: SpotPlacement
    public let kind: SpotKind
    public let look: SpotsModel.Entry?
    public var state: SpotState
    public var panelTop = SpotTokens.panelTop

    @MainActor
    public static func of(_ sheetID: String?, in model: SpotsModel) -> SpotSheetCard? {
        guard let sheetID else { return nil }
        if sheetID == RequestSheet.id, model.showsRequests, let request = model.requests.shown {
            return SpotSheetCard(id: sheetID, placement: model.requestPlace, kind: .launch, look: nil, state: SpotState(title: request.title, subtitle: request.detail), panelTop: model.panelTop)
        }
        let owner = OwnedSheet.owner(of: sheetID)?.spot ?? sheetID
        let visible = model.visible
        let source = sheetID == model.transition.id ? model.transition.page?.source : nil
        let index = visible.firstIndex { $0.id == owner } ?? source.flatMap { source in visible.firstIndex { $0.id == source } }
        guard let index, let placement = model.placements.first(where: { $0.index == index }) else { return nil }
        let entry = visible[index]
        let face = entry.state.face
        let isDrawn = entry.item == nil && face.draws(on: placement.size)
        return SpotSheetCard(id: entry.id, placement: placement, kind: entry.kind, look: isDrawn ? entry : nil, state: entry.shownState, panelTop: model.panelTop)
    }

    public func frame(scrollOffset: CGFloat) -> CGRect {
        placement.rect.offsetBy(dx: SpotTokens.halo, dy: panelTop - scrollOffset)
    }

    public func isSeen(scrollOffset: CGFloat, panelHeight: CGFloat) -> Bool {
        let middle = frame(scrollOffset: scrollOffset).midY
        let bottom = min(panelHeight, SpotTokens.windowHeight) - SpotTokens.halo - SpotTokens.hintBlock
        return middle >= panelTop + min(placement.rect.minY, 0) && middle <= bottom
    }
}
