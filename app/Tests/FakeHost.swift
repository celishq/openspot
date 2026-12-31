import Foundation
@testable import OpenspotCore

@MainActor
final class FakeHost: SpotsHost {
    var restarts = 0
    var dismissals = 0
    var rowsAtDismissal: [[String]] = []
    var focusReturns: [Bool] = []
    var formsAtDismissal: [String?] = []
    var edgeChanges: [(motion: PanelMotion?, edges: FlowEdges, rows: [String])] = []
    var shows = 0
    var isPointerOverDrop = false
    var draggedPaths: [String] = []
    var isMouseDown = false
    var pastedPaths: [String] = []
    var motions: [PanelMotion?] = []
    var lockMotions: [PanelMotion?] = []
    var floats: [String] = []
    var desktops: [[DesktopCard]] = []
    var landings: [String] = []
    var arranged: [Bool] = []
    var placeResets = 0
    var phases: [SheetTransition.Phase] = []
    var openings: [String?] = []
    var app = "/Apps/Openspot"
    var frontApp: MacApp?
    var prepared: [SpotItem] = []
    var glyphLists: [[String]] = []
    var cardGlyphs: [[String]] = []
    var heldEnds: [@MainActor () -> Void]?
    var heldRemovals: [@MainActor () -> Void]?
    weak var model: SpotsModel?

    nonisolated deinit {}


    func dismiss(returnsFocus: Bool) {
        focusReturns.append(returnsFocus)
        dismissals += 1
        formsAtDismissal.append(model?.form?.draft.form.title)
        rowsAtDismissal.append(model?.openItems?.shown.map(\.title) ?? [])
        model?.panelWillHide()
        model?.panelDidHide()
    }

    var raisesOverHub = false

    func show() {
        shows += 1
        if raisesOverHub, model?.raisePanel() == true { return }
        model?.panelWillShow()
    }

    var presents = 0
    var alerts: [AccessGrant] = []

    func alert(_ ask: AccessGrant) {
        alerts.append(ask)
    }

    var accessDrag: MacAccess?

    func showAccessDrag(into access: MacAccess?) {
        accessDrag = access
    }
    var atPresent: (() -> Void)?
    var focusTakes = 0

    func takeFocus() {
        focusTakes += 1
    }
    var heldDuringAsks: [Bool] = []
    var sheetsDuringAsks: [String?] = []

    func present() {
        presents += 1
        atPresent?()
    }

    var allowsActs = true
    var asked: [String] = []
    var timelineOpens = 0
    var timelineSpots: [String?] = []

    func openTimeline(spot: String?) {
        timelineOpens += 1
        timelineSpots.append(spot)
    }

    var wallpapers: [Wallpaper] = []
    var hasPictures = true

    func show(_ wallpapers: [Wallpaper]) -> Bool {
        if hasPictures { self.wallpapers = wallpapers }
        return hasPictures
    }

    func showDesktop(_ cards: [DesktopCard]) {
        desktops.append(cards)
    }

    var openedStores: [URL] = []

    func openStore(file: URL) {
        openedStores.append(file)
    }

    func allows(_ reason: String) async -> Bool {
        heldDuringAsks.append(model?.holdsFocus ?? false)
        sheetsDuringAsks.append(model?.openSheetID)
        asked.append(reason)
        return allowsActs
    }

    var toasts: [(note: ToastNote, spot: String)] = []
    var opened: [URL] = []

    var notes: [String] {
        toasts.filter { $0.note.kind == .failure }.map(\.note.words)
    }

    var confirms: [String] {
        toasts.filter { $0.note.kind != .failure }.map(\.note.words)
    }

    func toast(_ note: ToastNote, of spot: String) {
        toasts.append((note, spot))
    }

    func open(_ url: URL) {
        opened.append(url)
    }

    func applyConfig(_ config: Config) {
        if let key = config.panelKey { model?.entryKey = key }
    }

    var paints: [Theme.Colours] = []
    var corners: [Theme.Radius] = []
    var layOuts: [Theme.Layout] = []
    var widths: [CGFloat] = []

    func paint(_ look: Theme.Colours, corners radius: Theme.Radius) {
        paints.append(look)
        corners.append(radius)
    }

    func layOut(_ layout: Theme.Layout) {
        layOuts.append(layout)
    }

    func widen() {
        widths.append(SpotTokens.windowWidth)
    }

    var entryKeyIsOn = true

    func setEntryKey(on isOn: Bool) {
        entryKeyIsOn = isOn
    }

    var held: [[GlobalKey]] = []

    func hold(_ keys: [GlobalKey]) {
        held.append(keys)
    }

    func chooseFiles(for spot: Spot, then take: @escaping ([String]) -> Void) {}

    var chosenPaths: [String] = []
    var fileAsks: [[Bool]] = []

    func chooseFormFiles(folders: Bool, many: Bool, then take: @escaping ([String]) -> Void) {
        fileAsks.append([folders, many])
        take(chosenPaths)
    }

    func mediaType(of path: String) -> String {
        path.hasSuffix(".txt") ? "text/plain" : "application/octet-stream"
    }

    var submenus: [CGRect?] = []
    var submenuHomes: [MenuHome] = []

    func showSubmenu(beside row: CGRect, of menu: ActionMenuFrame, in home: MenuHome) {
        submenus.append(row)
        submenuHomes.append(home)
    }

    func hideSubmenu() {
        submenus.append(nil)
    }

    var reaches: [CGRect?] = []
    var roomRight = true

    func hasRoomRight(of sheet: CGRect, for width: CGFloat) -> Bool {
        roomRight
    }

    func reach(_ rect: CGRect?) {
        reaches.append(rect)
    }

    var peekHeights: [String: CGFloat] = [:]

    func peekHeight(of peek: Peek) -> CGFloat? {
        guard case .text(let text) = peek.look else { return nil }
        return peekHeights[text]
    }

    var peekReads: [[Peek.Look]] = []

    func readAhead(_ looks: [Peek.Look]) {
        peekReads.append(looks)
    }

    var floatsFollowingDrag: [Bool] = []

    func float(_ entry: SpotsModel.Entry, as kind: FloatKind, followsDrag: Bool) {
        guard kind != .menuItem else { return hangs.append(entry.id) }
        floats.append(entry.id)
        floatsFollowingDrag.append(followsDrag)
    }

    var hangs: [String] = []

    var raisesFloats = false
    var raises: [String] = []

    func raise(_ id: String) -> Bool {
        raises.append(id)
        return raisesFloats
    }

    func land(_ id: String) {
        landings.append(id)
    }

    func copy(_ file: URL) {}

    func prepare(_ items: [SpotItem], glyphs: [String]) async {
        prepared += items
        if !glyphs.isEmpty { glyphLists.append(glyphs) }
    }

    func prepareCards(glyphs: [String]) {
        cardGlyphs.append(glyphs)
    }

    private(set) var changeDepth = 0
    private(set) var disagreements = 0
    private(set) var hintWrites: [(motion: PanelMotion?, depth: Int)] = []
    private(set) var hiddenWrites: [(motion: PanelMotion?, depth: Int, query: String?)] = []
    private(set) var menuFootWrites: [(motion: PanelMotion?, depth: Int)] = []
    private(set) var fieldDropWrites: [(motion: PanelMotion?, depth: Int)] = []

    var isChanging: Bool {
        changeDepth > 0
    }

    var heldDuringArranges: [Bool] = []

    private var isHubShown = false

    func bringFront(_ front: FrontSurface) {
        if front == .hub, !isHubShown {
            isHubShown = true
            arranged.append(true)
            rooms.append("open hub")
            heldDuringArranges.append(model?.holdsFocus ?? false)
            hubOpenings.append(model.map(Self.hubLook) ?? "")
        }
        asides.append(front == .hub)
        rooms.append(front == .hub ? "aside" : "show")
        if front == .panel, model?.isShown == false { model?.panelWillShow() }
    }

    func closeHubWindow() {
        isHubShown = false
        arranged.append(false)
        rooms.append("close hub")
    }

    var hubOpenings: [String] = []

    static func hubLook(of model: SpotsModel) -> String {
        "\(model.hub.tab) \(model.hub.selection.picked ?? "-") \(String(describing: model.openPage))"
    }

    var asides: [Bool] = []
    var rooms: [String] = []

    func nextFrame(_ body: @escaping @MainActor () -> Void) {
        DispatchQueue.main.async(execute: body)
    }

    func resetPlace() {
        placeResets += 1
    }

    var motionLength: (PanelMotion) -> TimeInterval = { _ in 0 }

    func length(of motion: PanelMotion) -> TimeInterval {
        motionLength(motion)
    }

    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void) {
        motions.append(motion)
        let hint = model.map { ($0.panelHint, $0.sheetHint) }
        let hidden = model?.attachments.isHidden
        let query = model?.query
        let locks = model?.access.locks.keys.sorted()
        let menuFoot = model?.menuContentHeight
        let showsDrop = model?.incomingDrop.showsField
        changeDepth += 1
        body()
        if model?.access.locks.keys.sorted() != locks { lockMotions.append(motion) }
        changeDepth -= 1
        if let hidden, hidden != model?.attachments.isHidden { hiddenWrites.append((motion, changeDepth, query)) }
        if let model, menuFoot != model.menuContentHeight { menuFootWrites.append((motion, changeDepth)) }
        if let model, showsDrop != model.incomingDrop.showsField { fieldDropWrites.append((motion, changeDepth)) }
        if let model, let hint, hint != (model.panelHint, model.sheetHint) { hintWrites.append((motion, changeDepth)) }
        if let model, model.placements.contains(where: { !model.visible.indices.contains($0.index) }) { disagreements += 1 }
        if let edges = model?.flowEdges, edges != edgeChanges.last?.edges { edgeChanges.append((motion, edges, model?.openItems?.shown.map(\.title) ?? [])) }
        if let phase = model?.transition.phase { phases.append(phase) }
        openings.append(model?.runs.opening.moving)
        if heldEnds != nil { heldEnds?.append(completion) } else { completion() }
        lastMotion = motion
    }

    private(set) var joinedHints: [PanelMotion?] = []
    private var lastMotion: PanelMotion?

    func join(_ body: () -> Void) {
        let hint = model.map { ($0.panelHint, $0.sheetHint) }
        body()
        if let model, let hint, hint != (model.panelHint, model.sheetHint) { joinedHints.append(lastMotion) }
    }

    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void, removal: @escaping @MainActor () -> Void) {
        change(motion, body) { [weak self] in
            completion()
            if self?.heldRemovals != nil { self?.heldRemovals?.append(removal) } else { removal() }
        }
    }

    func restart() -> Bool {
        restarts += 1
        return true
    }

    func showPlayground(at place: PlaygroundPlace?) async -> Bool {
        true
    }
}

extension SpotsModel {
    var openPage: SettingsPage? {
        if case .settings(let page, _) = hub.page { page } else { nil }
    }
}
