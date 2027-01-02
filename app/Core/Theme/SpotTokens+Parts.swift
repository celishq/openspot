import Foundation

extension SpotTokens {
    public static let tableRow: CGFloat = 32
    public static let tableRowGap: CGFloat = 2
    public static let tableLine: CGFloat = 20
    public static let tableRowPadding: CGFloat = 6
    public static let tableTightGap: CGFloat = 9
    public static let tableTightScale: CGFloat = 12 / 13
    public static let tableTightTitles: CGFloat = 30
    public static let tableFade: CGFloat = 24
    public static let tableKeyStep: CGFloat = 120
    public static let tableZero = 0.5
    public static let tableCorner: CGFloat = 5
    public static let headingCorner: CGFloat = 8
    public static let headingInset: CGFloat = 8
    public static let headingIcon: CGFloat = 13
    public static let headingGap: CGFloat = 5
    public static let headingHeight: CGFloat = 22
    public static var listHeading: CGFloat { headingHeight + padding / 2 }
    public static let tableTitles: CGFloat = 20
    public static let tableFloatWidth: CGFloat = 640
    static let tableFloatCells = [12, 16]
    public static let tableColumnGap: CGFloat = 14
    public static let columnSlack: CGFloat = 3
    public static let leastColumn: CGFloat = 104
    public static let mostColumn: CGFloat = 200
    public static let fewestColumns = 4
    public static let leadColumns = 3
    public static let arrowWidth: CGFloat = 7
    public static let aliasGap: CGFloat = 6
    public static let fieldTextGap: CGFloat = 8
    public static let fieldCaretRoom: CGFloat = 3
    public static let formCaretInset: CGFloat = 5
    public static let tipGap: CGFloat = 4
    public static let tipWidth: CGFloat = 280
    public static let tipLines = 4
    public static let submenuGap: CGFloat = 4
    public static let peekGap: CGFloat = 12
    public static let peekWidth: CGFloat = 340
    public static let peekHeight: CGFloat = 380
    public static var floatMinSize: CGSize { CGSize(width: panelWidth, height: panelWidth) }
    public static let peekBackdropSide: CGFloat = 96
    public static let videoStills = 8
    public static let peekBackdropBlur: CGFloat = 9
    public static let peekBackdropStrength = 0.55
    public static let colorShare: CGFloat = 0.7
    public static let colorCornerShare: CGFloat = 0.25
    public static let cardLineReach: CGFloat = 6
    public static let cardTickWidth: CGFloat = 12
    public static let cardTickRing: CGFloat = 8
    public static let cardTickLine: CGFloat = 1.5
    public static var mediaRadius: CGFloat { layout.radius.media }
    public static let wordsTileCircleShare: CGFloat = 0.36
    public static let wordsTileIconShare: CGFloat = 0.5
    public static let wordsTileGap: CGFloat = 4
    public static let pictureScale: CGFloat = 2
    public static let pictureRimLine: CGFloat = 0.5
    public static let offScreen = CGPoint(x: -9000, y: -9000)
    public static let scrollFadeLength = 56.0
    public static let arrangeRegionRadius: CGFloat = 28
    public static var hubMargin: CGFloat { pageAccountInset }
    public static let hubButtonGap: CGFloat = 8
    public static let hubToolbarFoot: CGFloat = 10
    public static var hubTop: CGFloat { hubButtonGap - hubToolbarFoot }
    public static var hubCanvasEdges: CGFloat { hubTop + hubMargin }
    public static let hubStageInset: CGFloat = 24
    public static let pageFormTop: CGFloat = 18
    public static let hubListMin: CGFloat = 280
    public static let hubPaneRoom: CGFloat = 120
    public static let hubSidebarInset: CGFloat = 8
    public static let hubHidePill: CGFloat = 36
    public static let hubHidePillInset: CGFloat = 16
    public static var hubHidePillFoot: CGFloat { glyph + 2 * hubMargin }
    public static let hubPinchStep: CGFloat = 0.1
    public static let hubListMax: CGFloat = 360
    public static let hubDetailsMax: CGFloat = 1228
    public static var hubPanelSize: CGSize { CGSize(width: panelWidth, height: sevenRowHeight - 2 * halo) }
    public static var hubWindowMinSize: CGSize {
        CGSize(width: HubColumns.windowWidths.lowerBound, height: pageWindowMinSize.height)
    }
    public static var hubWindowSize: CGSize {
        CGSize(width: hubWindowMinSize.width + hubListMin, height: hubToolbar + hubPanelSize.height + hubCanvasEdges)
    }
    public static let hubDetailsLeast: CGFloat = 320
    public static var hubDetailsMin: CGFloat { max(hubDetailsLeast, width(columns: SpotSize.large.columns) + 2 * (pageFormInset + pageTileBleed)) }
    public static let hubToolbar: CGFloat = 52
    public static let hubRowPadding: CGFloat = 8
    public static let hubRowGap: CGFloat = 2
    public static let hubSelectionInset: CGFloat = 10
    public static let hubListIcon: CGFloat = 22
    public static let hubListRow: CGFloat = hubListIcon
    public static let hubSpotIcon: CGFloat = 28
    public static let hubSpotRow: CGFloat = 36
    public static let hubAccountIcon: CGFloat = 40
    public static let hubAccountRow: CGFloat = hubAccountIcon + hubRowPadding
    public static let hubDot: CGFloat = 7
    public static let groupGap: CGFloat = 8
    public static let hubHeadCountInset: CGFloat = 13
    public static let hubHeadLead: CGFloat = 4
    public static let hubHeroGap: CGFloat = 20
    public static let hubStageDash: CGFloat = 4
    public static let hubOverviewPicks = 3
    public static let hubNewPicks = 4
    public static let hubSearchPicks = 5
    public static let hubRowRadius: CGFloat = 8
    public static let scrollFadeDistance = 24.0
    public static let textLeading: CGFloat = 3
    public static let textLineGap: CGFloat = 1

    public static let toastMargin: CGFloat = 16
    public static let toastMaxWidth: CGFloat = 560
    public static let accessDragSize = CGSize(width: 340, height: 76)
    public static let accessDragIcon: CGFloat = 48
    public static let accessDragGap: CGFloat = 12
    public static let accessDragPadding: CGFloat = 14
    public static let toastGlyphGap: CGFloat = 8
    public static let toastIconInset: CGFloat = 9
    public static let toastSymbolScale: CGFloat = 0.6
    public static let toastPaddingY: CGFloat = 10
    public static let toastKeySpace: CGFloat = 2
    public static let toastRingLine: CGFloat = 4

    public static let attachmentCard: CGFloat = 28
    public static var attachmentCardRadius: CGFloat { attachmentIconRadius + attachmentInset }
    public static let attachmentInset: CGFloat = 1.5
    public static var attachmentIcon: CGFloat { attachmentCard - 2 * attachmentInset }
    public static var attachmentIconRadius: CGFloat { attachmentIcon * IconBody.corner }
    public static var attachmentSymbol: CGFloat { attachmentIcon * 0.5 }
    public static let attachmentBorder: CGFloat = 0.5
    public static var attachmentStep: CGFloat { attachmentCard * 0.25 }
    public static let attachmentShrink: CGFloat = 0.1
    public static let attachmentQuietIcon: CGFloat = 20
    public static var attachmentQuietScale: CGFloat { attachmentQuietIcon / attachmentIcon }
    public static var attachmentEdge: CGFloat { (cell - attachmentCard) / 2 }
    public static let attachmentCardFade = 0.3
    public static var attachmentSpreadGap: CGFloat { attachmentCard * 0.42 }
    public static var attachmentPitch: CGFloat { attachmentCard + attachmentSpreadGap }
    public static func badge(on tile: CGFloat) -> CGFloat { (tile * tile / 6).squareRoot() }
    public static func badgeGlyph(on tile: CGFloat) -> CGFloat { badge(on: tile) * 0.72 }
    public static let badgeNudge: CGFloat = 0.5
    public static func cardScale(on side: CGFloat) -> CGFloat { side / attachmentCard }
    public static let attachmentNearShadowRadius: CGFloat = 2.5
    public static let attachmentNearShadowDrop: CGFloat = 2
    public static let attachmentFarShadowRadius: CGFloat = 7
    public static let attachmentFarShadowDrop: CGFloat = 6
    public static let attachmentDot: CGFloat = 4
    public static let attachmentDotGap: CGFloat = 3
    public static let attachmentGap: CGFloat = 8
    public static let detailsLineLimit = 2
    public static let fieldLineLimit = 6
    public static let detailsCaptionLineLimit = 3

    public static let detailsTop: CGFloat = 9
    public static var detailsFoot: CGFloat { padding + glyphInset }
    public static let detailsLineGap: CGFloat = 1
    static let lineShare: CGFloat = 1.25
    static let glyphWidthShare: CGFloat = 0.55

    public static var detailsWidth: CGFloat { panelWidth - 2 * padding }
    public static var menuHeadInset: CGFloat { menuPadding + menuTextInset }
    public static func menuHeadWidth(in width: CGFloat) -> CGFloat {
        width - 2 * menuHeadInset
    }
    public static let menuHeadTitleLines = 2
    public static let menuDividerRoom: CGFloat = 9
    public static var menuHeadRoom: CGFloat { detailsHeight(lines: menuHeadTitleLines) - detailsTop - detailsFoot + 2 * menuPadding + dividerHeight }
    public static var menuHeadPicture: CGFloat { detailsHeight(lines: 1) - detailsTop - detailsFoot }
    public static let menuHeadBandShare: CGFloat = 0.625
    public static var menuHeadBandSize: CGSize {
        let width = menuHeadWidth(in: menuWidth)
        return CGSize(width: width, height: (width * menuHeadBandShare).rounded())
    }
    public static let menuHeadBandMaxShare: CGFloat = 1
    public static func menuHeadBandHeight(of pixels: CGSize?) -> CGFloat {
        guard let pixels, pixels.width > 0 else { return menuHeadBandSize.height }
        return (menuHeadBandSize.width * min(pixels.height / pixels.width, menuHeadBandMaxShare)).rounded()
    }

    static var menuHeadCharacters: Int { characters(in: menuHeadWidth(in: menuWidth) - menuHeadPicture - fieldTextGap) }
    static var menuHeadWideCharacters: Int { characters(in: menuHeadWidth(in: menuWidth)) }

    private static func characters(in width: CGFloat) -> Int {
        Int((width / (CGFloat(layout.type.body) * glyphWidthShare)).rounded(.down))
    }
    public static func menuHeadContent(room: CGFloat) -> CGFloat {
        max(0, room - 2 * menuPadding - dividerHeight)
    }

    public static var peekTextWidth: CGFloat { peekWidth - 4 * padding }
    public static var peekTextFrame: CGFloat { 5 * padding }

    static func lines(of text: String, size: Double, room: CGFloat) -> Int {
        max(1, Int((CGFloat(text.count) * CGFloat(size) * glyphWidthShare / room).rounded(.up)))
    }

    public static func detailsCaptionLines(of text: String) -> Int {
        lines(of: text, size: layout.type.detail, room: detailsWidth - glyph - fieldTextGap)
    }

    public static func detailsHeight(lines: Int, captionLines: Int = 1) -> CGFloat {
        let caption = CGFloat(captionLines) * CGFloat(layout.type.detail) * lineShare
        let body = lines == 0 ? 0 : detailsLineGap + CGFloat(lines) * CGFloat(layout.type.body) * lineShare
        return (detailsTop + detailsFoot + caption + body).rounded(.up)
    }

    public static var attachmentFit: Int {
        let room = panelWidth - padding - cardTextLeft + attachmentSpreadGap
        return max(AttachmentStack.pile, min(AttachmentStack.limit, Int(room / (attachmentCard + attachmentSpreadGap))))
    }

    public static func fieldRect(room: CGFloat) -> CGRect {
        CGRect(x: halo, y: halo, width: panelWidth, height: layout.fieldHeight + room)
    }

    public static func attachmentStack(count: Int) -> CGFloat {
        count == 0 ? 0 : attachmentCard + CGFloat(count - 1) * attachmentStep
    }

    public static var attachmentRow: CGFloat {
        attachmentCard + CGFloat(attachmentFit - 1) * attachmentPitch
    }

    public static var attachmentReach: CGFloat {
        2 * attachmentFarShadowRadius + attachmentFarShadowDrop
    }

    public static let metricBigRingLine: CGFloat = 8
    public static let metricRingLine: CGFloat = 4
    public static let metricBarLine: CGFloat = 4
    public static let ringInsideGap: CGFloat = 2
    public static let trendBar: CGFloat = 3
    public static let trendGap: CGFloat = 2
    public static let toneDot: CGFloat = 7
    public static let edgeMarkWidth: CGFloat = 44
    public static let lineTrendHeight: CGFloat = 12
    public static let lineRingSide: CGFloat = 30
    public static let lineRingLine: CGFloat = 2

    public static let menuBarPill = CGSize(width: 40, height: 24)
    public static let menuBarItemWidth: CGFloat = 48
    public static let menuBarTint = 0.2
    public static let menuBarPicture: CGFloat = 17
    public static let menuBarGap: CGFloat = 5
    public static let menuBarCountGap: CGFloat = 3
    public static let menuBarPadding: CGFloat = 6
    public static let menuBarRing: CGFloat = 14
    public static let menuBarRingLine: CGFloat = 2.5
    public static let menuBarBar: CGFloat = 2
    public static let menuBarBarGap: CGFloat = 1
    public static let menuBarBarsHeight: CGFloat = 14

    public static var partsWidth: CGFloat { layout.partsWidth }
    public static var partsMaxHeight: CGFloat { sheetMaxHeight - sheetFieldDrop - padding }
    public static let partGap: CGFloat = 6
    public static let partMaxRound: CGFloat = 44
    public static var partFieldRoom: CGFloat { listRow + rowGap }
    public static let dividerHeight: CGFloat = 1
    public static let partGroupGap: CGFloat = 24
    public static let keycapSide: CGFloat = 52
    public static let keycapGap: CGFloat = 6
    public static let keycapPlus: CGFloat = 12
    public static let keycapHintGap: CGFloat = 4
    public static let keycapHintLine: CGFloat = 13
    public static let keycapStatusGap: CGFloat = 8
    public static let keycapStatusInset: CGFloat = 16
    public static let keycapCorner: CGFloat = 8
    public static let buttonKeyCorner: CGFloat = 5
    public static let buttonKeyPaddingX: CGFloat = 6
    public static let buttonKeyPaddingY: CGFloat = 2
    public static let cardButton: CGFloat = 32
    public static let keycapEdge: CGFloat = 2.5
    public static let keycapLitEdge: CGFloat = 2
    public static let keycapGlow: CGFloat = 2.5
    public static let keycapDashLine: CGFloat = 1.5
    public static let menuMargin: CGFloat = 16
    public static let backdropLeastFade: CGFloat = 16
    public static var backdrop: Theme.Backdrop { layout.backdrop }
    public static let backdropMaskScale: CGFloat = 0.4
    public static let backdropCoverScale: CGFloat = 0.25
    public static let backdropFadeSteps = 64
    public static let backdropMaskBytes = 16 * 1024 * 1024
    public static let backdropLeastBlur: CGFloat = 0.25
    public static let backdropBlurResponse: CGFloat = 1.2
    public static let cardShadowReach: CGFloat = 3

    public static let swatchSize: CGFloat = 22
    public static let smallSwatch: CGFloat = 16
    public static let partLineGap: CGFloat = 8
    public static let narrowCell: CGFloat = 80
    public static let narrowGap: CGFloat = 2
    public static let partSymbolWidth: CGFloat = 22
    public static let nodeBorder: CGFloat = 1
    public static let chipPaddingY: CGFloat = 5
    public static let choiceChevronGap: CGFloat = 4
    public static let choiceCardScale: CGFloat = 0.64
    public static var choiceCard: CGFloat { attachmentCard * choiceCardScale }
    public static let choiceMenuIcon: CGFloat = 16
    public static let menuRowIcon: CGFloat = 20
    public static var choiceMenuPixels: Int { Int((choiceMenuIcon / IconBody.share * pictureScale).rounded(.up)) }
    public static let colorBarWidth: CGFloat = 4
    public static let colorBarGap: CGFloat = 8

    public static let slotSwitchGap: CGFloat = 8
    public static let solidSwitchWidth: CGFloat = 36
    public static let solidSwitchHeight: CGFloat = 16
    public static let solidSwitchInset: CGFloat = 2
    public static let slotButton: CGFloat = 28
    public static let choiceListRows = 8
    public static let stackDot: CGFloat = 5
    public static let stackDots: CGFloat = 10
    public static let stackDotsGap: CGFloat = 1
    public static let slotChipPaddingX: CGFloat = 12

    public static let workThickLine: CGFloat = 4
    public static let workThinLine: CGFloat = 2.5
    public static let workSquareShare: CGFloat = 0.28
    public static let workSquareCorner: CGFloat = 0.06
    public static let toneDotParts: CGFloat = 4
    public static let toneDotLeast: CGFloat = 5
    public static let toneDotShiftParts: CGFloat = 12
    public static let dragIconSide: CGFloat = 32
    public static let dragFan: CGFloat = 6
    public static let menuDragStart: CGFloat = 6

    public static let playgroundWindowSize = CGSize(width: 1120, height: 760)
    public static let timelineWindowSize = CGSize(width: 1180, height: 760)
    public static let timelineList: ClosedRange<CGFloat> = 300...420
    public static let timelineRowIcon: CGFloat = 16
    public static let timelineRowPicture: CGFloat = 20
    public static let timelineIntroWidth: CGFloat = 340
    public static let dialogInset: CGFloat = 20
    public static let dialogTile: CGFloat = 28
    public static let dialogGap: CGFloat = 16
    public static let timelineRowBadge: CGFloat = 10
    public static let timelineRowBadgeShift: CGFloat = 3
    public static let timelineThumbRadius: CGFloat = 4
    public static let timelineCardIcon: CGFloat = 48
    public static let timelineFileIcon: CGFloat = 32
    public static let timelineFileLimit = 6
    public static let timelineShortText = 60
    public static let timelineLongText = 280
    public static let timelineTextHeight: CGFloat = 320
    public static let timelineCardMinWidth: CGFloat = 380
    public static let timelineFootPadding: CGFloat = 14
    public static let timelineFootIcon: CGFloat = 20
    public static let timelineFanWidth: CGFloat = 400
    public static let timelineFanHeight: CGFloat = 220
    public static let timelineFanLines = 6
    public static let timelineFanLimit = 4
    public static let timelineBadge: CGFloat = 26
    public static let timelineBadgeSide: CGFloat = 4
    public static let timelineBadgeRing: CGFloat = 2.5
    public static let timelineFanTurns: [Double] = [0, -5, 4, -8]
    public static let timelineFanShifts: [CGSize] = [.zero, CGSize(width: -18, height: -12), CGSize(width: 20, height: -20), CGSize(width: -26, height: -30)]
    public static let timelineStageTop: CGFloat = 72
    public static let timelineStageSide: CGFloat = 56
    public static let timelineStageFoot: CGFloat = 200
    public static let timelineMomentRadius: CGFloat = 18
    public static let timelineBehindRise: CGFloat = 28
    public static let timelineBehindShrink: CGFloat = 0.05
    public static let timelineBehindFade: Double = 0.2
    public static let timelineCardPadding: CGFloat = 28
    public static let timelineCardWidth: CGFloat = 620
    public static let timelineFootGap: CGFloat = 12
    public static let timelineFootHeight: CGFloat = 64
    public static let timelineButtonWidth: CGFloat = 120
    public static let timelineShade: CGFloat = 28
    public static let timelineDrop: CGFloat = 12
    public static let timelineGap: CGFloat = 8
    public static let playgroundEditorMin: CGFloat = 320
    public static let playgroundStageMin: CGFloat = 380
    public static let playgroundHeaderPadding: CGFloat = 16
    public static let playgroundGutterWidth: CGFloat = 36
    public static let playgroundGutterGap: CGFloat = 8
    public static let playgroundEditorInset = CGSize(width: 8, height: 12)
    public static let pageWindowMinSize = CGSize(width: pageSidebarMax + pageMinWidth, height: 460)
    public static let pageSidebarIdeal: CGFloat = 220
    public static let pageSidebarMax: CGFloat = 240
    public static let pageMinWidth: CGFloat = 440
    public static let pagePadding: CGFloat = 24
    public static let pageCompactTile: CGFloat = 32
    public static let pageCompactGap: CGFloat = 12
    public static let pageCompactPadding: CGFloat = 4
    public static let pageHeadingGap: CGFloat = 20
    public static let pageAccountInset: CGFloat = 10
    public static let pageFormWidth: CGFloat = 640
    public static let pageMargin: CGFloat = 20
    public static let pageHeader: CGFloat = 52
    public static let pageSearch: CGFloat = 28
    public static let pageFormInset: CGFloat = 20
    public static let pageRowInset: CGFloat = 10
    public static let pageRowDivider: CGFloat = 1
    public static let pageToolbarTitleGap: CGFloat = 12
    public static let pageBarFade: CGFloat = 14
    public static let pageSectionTile: CGFloat = 20
    public static let pageRowTile: CGFloat = 24
    public static let pageTileNudges: [String: CGSize] = ["hand.tap": CGSize(width: -0.0125, height: -0.04)]

    public static func pageTileNudge(of symbol: String, box: CGFloat) -> CGSize {
        guard let share = pageTileNudges[symbol] else { return .zero }
        return CGSize(width: share.width * box, height: share.height * box)
    }
    public static let pageFoundTile: CGFloat = 24
    public static let pagePlaceMinWidth: CGFloat = 132
    public static let pagePlaceHeight: CGFloat = 104
    public static let pagePlaceRadius: CGFloat = 10
    public static let pagePlaceScale: CGFloat = 0.55
    public static let pagePlaceFieldWidth: CGFloat = 220
    public static let pagePlaceSymbol: CGFloat = 8
    public static let pagePlaceWindowIcon: CGFloat = 20
    public static let pagePlaceTyped = 3
    public static let pagePlaceItems = 2
    public static let pageInfoWidth: CGFloat = 240
    public static let pageInfoPadding: CGFloat = 12
    public static let pageHeroGap: CGFloat = 8
    public static let pageEmptyPadding: CGFloat = 24
    public static let pageFormHeight: CGFloat = 360
    public static let pageNotePadding: CGFloat = 12
    public static let pageKeyGapShare: CGFloat = 0.12
    public static let pageKeyRadius: CGFloat = 6
    public static let pageKeyIcon: CGFloat = 14
    public static let pageKeyIconShare: CGFloat = 0.35
    public static let pageHalfKeyIconShare: CGFloat = 0.3
    public static let pageHalfKeyGapShare: CGFloat = 0.06
    public static let pageKeyRing: CGFloat = 2
    public static let pageKeyLineGap: CGFloat = 12
    public static let pageKeyLineHeight: CGFloat = 32

    public static func pageKeyIcon(unit: CGFloat, isHalf: Bool) -> CGFloat {
        min(pageKeyIcon, unit * (isHalf ? pageHalfKeyIconShare : pageKeyIconShare))
    }

    public static let pageTileCorner: CGFloat = 0.26
    public static let pageTileRim: CGFloat = 0.5
    public static let pageTileShadowRadius: CGFloat = 0.5
    public static let pageTileShadowDrop: CGFloat = 0.5
    public static let pageTileFarShadowRadius: CGFloat = 1.5
    public static let pageTileFarShadowDrop: CGFloat = 1
    public static let pageTileGlyphShadowRadius: CGFloat = 1
    public static let pageTileGlyphShadowDrop: CGFloat = 0.5
    public static let pageTileShadowReach: CGFloat = 2 * pageTileFarShadowRadius + pageTileFarShadowDrop + pageTileRim
    public static let pageTileLightEnd: CGFloat = 0.55
    public static let pageBadge: CGFloat = 18
    public static let pageRowGap: CGFloat = 10
    public static let canDoLabel: CGFloat = 52
    public static let canDoFactGap: CGFloat = 10
    public static let pageRim: CGFloat = 0.5
    public static let pageGroupGap: CGFloat = 8
    public static let pageTitleGap: CGFloat = 4
    public static let pageLineGap: CGFloat = 1
    public static let pageTrailingGap: CGFloat = 8
    public static let pageValueGap: CGFloat = 12
    public static let pageRecordHeight: CGFloat = 24
    public static let pageRecordWidth: CGFloat = 132
    public static let pageRecordRing: CGFloat = 1
    public static let pageRecordClear: CGFloat = 5
    public static let pageRecordCorner: CGFloat = 5
    public static let pageSwitchWidth: CGFloat = 44
    public static let pageOpenFieldWidth = pageRecordWidth + pageValueGap + pageSwitchWidth
    public static let pageFieldWidth: CGFloat = 220
    public static let pageFieldHeight: CGFloat = 24
    public static let pageSecretInset: CGFloat = 4
    public static let pageTitleMinWidth: CGFloat = 120
    public static let pageTableHeight: CGFloat = 120
    public static let pageTableButton: CGFloat = 22
    public static let pageUseGap: CGFloat = 6
    public static let pageLookWallShare: CGFloat = 1.0 / 3
    public static let pageLookChip: CGFloat = 32
    public static let pageLookChipPadding: CGFloat = 12
    public static let pageLookSwatch: CGFloat = 16
    public static var pageLookSwatchRim: CGFloat { pageLookSwatch / 4 }
    public static let pageLookWords: CGFloat = 6
    public static let pageLookRing: CGFloat = 2
    public static let pageLookColumns = 4
    public static let pageLookDash: [CGFloat] = [5, 4]
    public static let pagePictureWidth: CGFloat = 128
    public static let pagePictureHeight: CGFloat = 144
    public static let pageStagePictureHeight: CGFloat = 300
    public static let pagePictureCorner: CGFloat = 10
    public static let pagePictureGap: CGFloat = 12
    public static let pagePictureName: CGFloat = 6
    public static let pagePictureRingGap: CGFloat = 3
    public static let pageWishLines = 3
    public static let filePreviewSize = CGSize(width: 640, height: 760)
    public static let pageSheetWidth: CGFloat = 460
    public static let pageSheetPadding: CGFloat = 24
    public static let pageSheetGap: CGFloat = 14
    public static let pageWordsGapX: CGFloat = 24
    public static let pageWordsGapY: CGFloat = 8
    public static let pageWordsNumber: CGFloat = 18
    public static let pagePhraseHeight: CGFloat = 76
    public static let pagePhrasePadding: CGFloat = 6
    public static let pagePhraseCorner: CGFloat = 7
    public static let pageDot: CGFloat = 7

    public static let builtIn = Theme.Layout()
    public static let windowFooterGap: CGFloat = builtIn.space.columnGap
    public static let windowFooterPadding: CGFloat = builtIn.space.padding
    public static let windowRowPadding: CGFloat = 10

    public static let emblemSide: CGFloat = 26

    public static let storeMarkerWidth: CGFloat = 18

    public static let readmeWidth: CGFloat = 520
    public static let markdownBlockGap: CGFloat = 12
    public static let markdownLineGap: CGFloat = 4
    public static let markdownParagraphGap: CGFloat = 8
    public static func markdownHeadingRise(_ level: Int?) -> CGFloat {
        switch level {
        case 1: 5
        case 2: 2
        default: 0
        }
    }
    public static let markdownMarkerWidth: CGFloat = 18
    public static let markdownQuoteBar: CGFloat = 3
    public static let markdownCodePadding: CGFloat = 8
    public static let markdownCodeRadius: CGFloat = 4
    public static let markdownTableGap: CGFloat = 16
    public static let markdownMediaHeight: CGFloat = 240
    public static let markdownLinkDrop: CGFloat = 2
    public static let markdownLinkLine: CGFloat = 1

    public static let pageTileRadius: CGFloat = 14
    public static let pageTileGap: CGFloat = 12
    public static let pageTileColumns = 2
    public static let pageTypeSegments = 5
    public static let pageMenuFooterLines = 2
    public static let storePreviewWidth: CGFloat = 240
    public static let storePreviewHeight: CGFloat = 84
    public static let dragStart: CGFloat = 10
    public static let hubSlotRing: CGFloat = 1
    public static let hubSlotDash: CGFloat = 2
    public static let hubSlotInset: CGFloat = 4
    public static let emptyCardRing: CGFloat = 1
    public static let emptyCardDash: CGFloat = 3
    public static let hubSlotOfferWidth: CGFloat = 240
    public static let hubSlotOfferHeight: CGFloat = 260
    public static let pageTileBleed: CGFloat = 10
    public static let storeMarkGap: CGFloat = 2
    public static let storeMarkPadding: CGFloat = 6
    public static let cornerWordPadding: CGFloat = 6
    public static let headingFace = 24.0
    public static let leadFace = 15.0
    public static let displayFace = 80.0
    public static let headingLeading: CGFloat = 5
    public static let leadLeading: CGFloat = 3.5
    public static let stepTextPull: CGFloat = 5
    public static let stepTextDrop: CGFloat = 3
    public static let stepDetailLines = 2
    public static let chopGap: CGFloat = 12
    public static let chopTile: CGFloat = 72
    public static let chopTileRadius: CGFloat = 18
    public static let chopTileEmblem: CGFloat = 0.62
    public static let chopRowInset: CGFloat = 12
    public static let chopLabelInsetX: CGFloat = 8
    public static let chopLabelInsetY: CGFloat = 4
    public static let chopLabelRoom: CGFloat = 16
    public static let accountChopSide: CGFloat = 100
    public static let accountChopGap: CGFloat = 12
    public static let accountChopLineGap: CGFloat = 8
    public static let accountLayerTile: CGFloat = 96
    public static let accountLayerCorner: CGFloat = 16
    public static let accountLayerInset: CGFloat = 12
    public static let accountCardCorner: CGFloat = 16
    public static let accountCardRing: CGFloat = 1.5
    public static let accountCardWidth: CGFloat = 320
    public static let accountCardHeight: CGFloat = 200
    public static let typingPause: Duration = .milliseconds(300)
    public static let storeFetchRest: Duration = .milliseconds(250)
    public static let chopMarkShadow: CGFloat = 5
    public static let chopMarkShadowDrop: CGFloat = 2
    public static let chopRowGap: CGFloat = 14
    public static let chopHalfTurn = 180.0
    public static let chopFlipSwitch = 0.5
    public static let chopLineGap: CGFloat = 4
    public static let chopMarkGap: CGFloat = 6
    public static let chopMarkShare: CGFloat = 0.37
    public static let chopMarkReach: CGFloat = 0.2
    public static let chopSymbolCanvas: CGFloat = 256
    public static let chopSymbolShare: CGFloat = 0.65
    public static let chopReleaseSide: CGFloat = 28
    public static let chopTimelinePad: CGFloat = 6
    public static let chopTimelineDash: CGFloat = 3
    public static let sharedFileGap: CGFloat = 6
    public static let sharedPictureSide: CGFloat = 68
    public static let sharedPictureWidth: CGFloat = 54
    public static let sharedProgressWidth: CGFloat = 120
    public static let sharedGlyphDrop: CGFloat = 8
    public static let appIconMargin: CGFloat = 100.0 / 1024
    public static let foldedRows = 3
    public static let partShades = [1, 0.68, 0.45, 0.28]
    public static let ringPartGap = 0.012
    public static let barPartGap: CGFloat = 2
    public static let windowDragStart: CGFloat = 3
    public static let windowGuideSnap: CGFloat = 16
    public static let windowGuideRail: CGFloat = 48
    public static let windowGuideLine: CGFloat = 1
    public static let windowGuideGap: CGFloat = 8
    public static let windowGuideFade: CGFloat = 0.4
    public static let windowGuideDash: CGFloat = 6
    public static let windowGuideDashGap: CGFloat = 6
    public static var windowGuideReach: CGFloat { panelWidth / 2 + windowGuideGap }
    public static let windowGuideRiddenLine: CGFloat = 2
    public static let windowGuideShadow: CGFloat = 1.5
    public static let fieldHandleDot: CGFloat = 4
    public static let fieldHandleGap: CGFloat = 4
    public static let fieldHandleColumns = 3
    public static let fieldHandleRows = 2
    public static let fieldHandleLift: CGFloat = 10
    public static let fieldHandlePad: CGFloat = 12

    public static var fieldHandleSize: CGSize {
        CGSize(
            width: CGFloat(fieldHandleColumns) * fieldHandleDot + CGFloat(fieldHandleColumns - 1) * fieldHandleGap,
            height: CGFloat(fieldHandleRows) * fieldHandleDot + CGFloat(fieldHandleRows - 1) * fieldHandleGap
        )
    }

    public static var fieldHandleRect: CGRect {
        let field = fieldRect(room: 0)
        let size = fieldHandleSize
        let height = fieldHandleLift + size.height + fieldHandlePad
        return CGRect(x: field.midX - size.width / 2 - fieldHandlePad, y: field.minY - height, width: size.width + 2 * fieldHandlePad, height: height)
    }
}
