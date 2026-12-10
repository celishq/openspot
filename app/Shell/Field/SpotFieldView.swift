import OpenspotCore
import SwiftUI

struct SpotFieldView: View {
    static var rect: CGRect { SpotTokens.fieldRect(room: 0) }

    let model: SpotsModel
    let isOpen: Bool
    let isInSheet: Bool
    let isInstall: Bool
    let showsField: Bool
    let surfaceIsOut: Bool
    var sheet: (morph: SheetMorph, cardRadius: CGFloat)?
    var isGlass = false
    @FocusState private var isFocused: Bool
    @State private var isOverGrip = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if isGlass {
                glass
                    .modifier(FieldPlace(isShown: model.isShown))
                    .modifier(SpotMenuDim(model: model, index: nil, aroundChip: true))
                    .morph(showsField ? 1 : 0, opacity: { SheetMorph.sheetOpacity(at: $0) })
            } else {
                searchField
                    .morph(showsField ? 1 : 0, opacity: { SheetMorph.sheetOpacity(at: $0) })
                    .allowsHitTesting(showsField && !model.isArranging)
                SpotFieldHandle(isOn: showsField && model.handleArea != nil, isOverGrip: isOverGrip)
                promptLayer
                    .modifier(SpotMenuDim(model: model, index: nil, aroundChip: true))
                    .modifier(SpotFaded())
                    .spotShown(model.arranging != .quick)
                SpotArrangeHeader(model: model)
                    .modifier(SpotFaded())
                    .spotShown(model.arranging == .quick)
                    .allowsHitTesting(model.arranging == .quick)
            }
        }
        .modifier(FieldDim(isDim: model.dimsField))
        .modifier(SpotMenuDim(model: model, index: nil))
        .background { if !isGlass { SpotFieldFocus(model: model, isFocused: $isFocused) } }
    }

    private var place: CGRect {
        isInSheet ? Self.sheetRow(top: model.fieldTop) : panelPlace
    }

    private var panelPlace: CGRect {
        model.fieldRect
    }

    private var height: CGFloat {
        SpotTokens.cell + (isInSheet ? 0 : model.fieldRoom)
    }

    private var glass: some View {
        SpotSurface(rect: place, radius: fieldRadius, glass: isInstall ? 0 : 1)
            .morph(progress, opacity: glassLook)
    }

    private var searchField: some View {
        let place = place
        let top = isInSheet ? Self.sheetTop(top: model.fieldTop) : SpotTokens.halo
        let glyphLeft = isInSheet ? Self.sheetGlyphLeft : SpotTokens.halo + SpotTokens.padding
        return ZStack(alignment: .topLeading) {
            SpotTheme.highlight.opacity(SpotTheme.fill)
                .clipShape(SpotSurfaceShape(rect: place, radius: fieldRadius))
                .contentShape(SpotSurfaceShape(rect: place, radius: fieldRadius))
                .spotShown(isInSheet)
                .mask { insideSheet }
            ZStack(alignment: .topLeading) {
                SpotFieldPrompt.glyph
                    .offset(x: glyphLeft, y: top)
                    .modifier(SpotMenuDim(model: model, index: nil, aroundChip: true))
                searchText
                    .frame(width: textWidth, height: height, alignment: .leading)
                    .transaction { $0.animation = nil }
                    .modifier(SpotPileFade(model: model, isOn: !isInSheet, width: textWidth, pileLeft: Self.attachmentLeft - fieldTextLeft))
                    .modifier(SpotAttachmentCover(model: model))
                    .offset(x: fieldTextLeft, y: top)
                    .modifier(SpotMenuDim(model: model, index: nil, aroundChip: true))
                SpotSlashMark(model: model, lines: lines)
                    .frame(width: textWidth, height: height, alignment: .leading)
                    .transaction { $0.animation = nil }
                    .modifier(SpotPileFade(model: model, isOn: !isInSheet, width: textWidth, pileLeft: Self.attachmentLeft - fieldTextLeft))
                    .modifier(SpotAttachmentCover(model: model))
                    .offset(x: fieldTextLeft, y: top)
                    .allowsHitTesting(false)
                ZStack(alignment: .topLeading) {
                    SpotAttachmentStack(model: model)
                        .frame(width: SpotTokens.attachmentStack(count: AttachmentStack.pile), height: SpotTokens.cell, alignment: .trailing)
                        .offset(x: Self.attachmentLeft, y: top)
                }
                .morph(progress, opacity: { SheetMorph.cardOpacity(at: $0) })
                .allowsHitTesting(!isInSheet)
            }
            .morph(progress, opacity: crossing)
            .modifier(SpotFaded())
            .spotShown(model.showsFieldContent && !model.incomingDrop.showsField)
            .allowsHitTesting(!model.incomingDrop.showsField)
            .modifier(SpotShownFade(isShown: model.isShown))
            if let drop = model.incomingDrop.field {
                SpotDropView(drop: drop)
                    .padding(.horizontal, SpotTokens.padding)
                    .frame(width: Self.rect.width, height: Self.rect.height)
                    .offset(x: Self.rect.minX, y: Self.rect.minY)
                    .spotShown(model.incomingDrop.showsField)
                    .allowsHitTesting(model.incomingDrop.showsField)
            }
        }
        .font(SpotType.input)
        .foregroundStyle(SpotTheme.glassInk)
        .modifier(WindowDragGrip(isOn: !isInSheet && !model.isArranging))
        .background(alignment: .topLeading) {
            if !isGlass {
                Color.clear
                    .frame(width: Self.rect.width, height: height)
                    .transaction { $0.animation = nil }
                    .contentShape(Rectangle())
                    .onContinuousHover(coordinateSpace: .named(SpotsView.windowSpace)) { phase in
                        if case .active = phase { model.point(at: .field) }
                        let isOver = if case .active(let point) = phase { dragsPanel(at: point) } else { false }
                        if isOver != isOverGrip { isOverGrip = isOver }
                    }
                    .offset(x: Self.rect.minX, y: Self.rect.minY)
            }
        }
        .modifier(FieldPlace(isShown: model.isShown))
    }

    private func dragsPanel(at point: CGPoint) -> Bool {
        guard !isInSheet else { return false }
        guard !model.query.isEmpty else { return true }
        return !CGRect(x: fieldTextLeft, y: SpotTokens.halo, width: textWidth, height: height).contains(point)
    }

    static func sheetRow(top: SheetTop) -> CGRect {
        CGRect(
            x: SpotTokens.halo + SpotTokens.padding,
            y: SpotTokens.halo + top.fieldY,
            width: SpotTokens.panelWidth - 2 * SpotTokens.padding,
            height: SpotTokens.listRow
        )
    }
    static func sheetTop(top: SheetTop) -> CGFloat {
        SpotTokens.halo + top.fieldY - (SpotTokens.cell - SpotTokens.listRow) / 2
    }
    static var sheetGlyphLeft: CGFloat { SpotTokens.halo + 2 * SpotTokens.padding + (SpotTokens.listIconSize - SpotTokens.glyph) / 2 }
    static var sheetTextLeft: CGFloat { SpotTokens.halo + 2 * SpotTokens.padding + SpotTokens.listIconSize + SpotTokens.fieldTextGap }
    static var sheetRadius: CGFloat { SurfaceEdge.sheet.inner().radius }
    static var fieldTextWidth: CGFloat { SpotTokens.panelWidth - 4 * SpotTokens.padding - SpotTokens.listIconSize - SpotTokens.fieldTextGap }

    private var lines: Int {
        isInSheet ? 1 : SpotTokens.fieldLineLimit
    }

    private var textWidth: CGFloat {
        isInSheet ? Self.fieldTextWidth : Self.rect.maxX - SpotTokens.padding - fieldTextLeft
    }

    static var attachmentLeft: CGFloat {
        rect.maxX - SpotTokens.attachmentEdge - SpotTokens.attachmentStack(count: AttachmentStack.pile)
    }

    static var panelTextLeft: CGFloat { SpotTokens.halo + SpotTokens.padding + SpotTokens.glyph + SpotTokens.fieldTextGap }

    private var fieldTextLeft: CGFloat {
        isInSheet ? Self.sheetTextLeft : Self.panelTextLeft
    }

    private static let enter = KeyEquivalent("\u{3}")

    private static var isComposing: Bool {
        (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() == true
    }

    private var searchText: some View {
            SpotSearchText(model: model, sheetWord: isOpen ? sheetWord : nil, lines: lines)
                .textFieldStyle(.plain)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    if !isInSheet { model.takeFieldRoom(max(0, height - SpotType.inputLine)) }
                }
                .focused($isFocused)
                .onKeyPress(keys: [.return, Self.enter]) { press in
                    guard press.modifiers.isDisjoint(with: [.command, .option, .control]), !Self.isComposing else { return .ignored }
                    _ = model.handleSearchKey(ActionKey(name: "return", isShift: press.modifiers.contains(.shift)))
                    return .handled
                }
                .onKeyPress(keys: [.downArrow, .upArrow, .leftArrow, .rightArrow]) { press in
                    if Self.isComposing { return .ignored }
                    let name = press.key == .downArrow ? "down" : press.key == .upArrow ? "up" : press.key == .leftArrow ? "left" : "right"
                    return model.handleSearchKey(ActionKey(name: name, isCommand: press.modifiers.contains(.command), isRepeat: press.phase == .repeat)) ? .handled : .ignored
                }
    }

    private var promptLayer: some View {
        let top = isInSheet ? Self.sheetTop(top: model.fieldTop) : SpotTokens.halo
        let left = fieldTextLeft
        return promptWords
            .frame(width: textWidth, height: SpotTokens.cell, alignment: .leading)
            .offset(x: left, y: top)
            .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
            .morph(showsField ? 1 : 0, opacity: { SheetMorph.sheetOpacity(at: $0) })
            .modifier(SpotShownFade(
                isShown: model.isShown,
                hiddenScale: MotionTokens.hiddenScale,
                anchor: UnitPoint(x: UnitPoint.center.x, y: (SpotTokens.halo + SpotTokens.cell / 2) / SpotTokens.windowHeight)
            ))
            .allowsHitTesting(false)
    }

    private var promptWords: some View {
        SpotFieldPrompt(word: sheetWord, progress: progress)
            .morph(progress, opacity: crossing)
        .modifier(SpotEmptyField(model: model, isHidden: model.incomingDrop.showsField))
        .modifier(SpotAttachmentCover(model: model))
    }

    private var sheetWord: String {
        if let word = model.formPickWord { return SearchPrompt.word(for: word) }
        let id = model.transition.id
        return model.sheetEntry(id)?.searchWord ?? ""
    }

    private var progress: Double {
        isOpen ? 1 : 0
    }

    private var crossing: ((Double) -> Double)? {
        guard let morph = sheet?.morph else { return nil }
        let header = CGRect(x: SpotTokens.padding, y: SpotTokens.padding, width: SpotTokens.panelWidth - 2 * SpotTokens.padding, height: SpotTokens.glyph)
        let line = SpotType.inputLine
        let field = panelPlace
        let rest = field.minY + (SpotTokens.cell - line) / 2
        let drop = model.fieldTop.fieldY - (SpotTokens.cell - SpotTokens.listRow) / 2
        return { progress in
            let words = CGRect(x: field.minX, y: rest + drop * CGFloat(progress), width: field.width, height: line)
            return morph.wordsOpacity(of: words, header: header, at: progress)
        }
    }

    private var sheetShape: SpotSurfaceShape? {
        sheet.map { isOpen ? SpotSurfaceShape(rect: $0.morph.sheet, radius: SpotTokens.cardRadius) : SpotSurfaceShape(rect: $0.morph.card, radius: $0.cardRadius) }
    }

    private var glassLook: ((Double) -> Double)? {
        guard let morph = sheet?.morph else { return nil }
        let rest = panelPlace
        let row = Self.sheetRow(top: model.fieldTop)
        return { progress in
            let t = CGFloat(progress)
            let field = CGRect(
                x: rest.minX + (row.minX - rest.minX) * t,
                y: rest.minY + (row.minY - rest.minY) * t,
                width: rest.width + (row.width - rest.width) * t,
                height: rest.height + (row.height - rest.height) * t
            )
            return morph.fieldGlassOpacity(of: field, at: progress)
        }
    }

    @ViewBuilder
    private var insideSheet: some View {
        if let sheetShape {
            sheetShape.fill(SpotTheme.mask)
        } else {
            SpotTheme.mask
        }
    }

    private var fieldRadius: CGFloat {
        isInSheet ? Self.sheetRadius : Self.panelRadius
    }

    private static var panelRadius: CGFloat {
        SurfaceEdge(card: .strip).radius
    }

}

private struct FieldPlace: ViewModifier {
    let isShown: Bool

    func body(content: Content) -> some View {
        content
            .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
            .animation(SpotMotion.fade(isShown: isShown)) {
                $0.scaleEffect(isShown ? 1 : MotionTokens.hiddenScale, anchor: UnitPoint(x: UnitPoint.center.x, y: SpotFieldView.rect.midY / SpotTokens.windowHeight))
            }
    }
}

private struct FieldDim: ViewModifier {
    let isDim: Bool

    func body(content: Content) -> some View {
        content
            .environment(\.spotFade, isDim ? SpotTheme.unfocusedCardStrength : 1)
            .animation(SpotMotion.grow(isOpen: isDim), value: isDim)
    }
}
