import Foundation

extension SpotTokens {
    public static let arrowWidth: CGFloat = 7
    public static let fieldTextGap: CGFloat = 8
    public static let tipGap: CGFloat = 4
    public static let tipWidth: CGFloat = 280
    public static let tipLines = 4
    public static let submenuGap: CGFloat = 4
    public static let peekGap: CGFloat = 12
    public static let peekWidth: CGFloat = 340
    public static let peekHeight: CGFloat = 380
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
    public static var libraryMargin: CGFloat { settingsAccountInset }
    public static let libraryButtonGap: CGFloat = 8
    public static let libraryToolbarFoot: CGFloat = 10
    public static var libraryTop: CGFloat { libraryButtonGap - libraryToolbarFoot }
    public static let pageFormTop: CGFloat = 18
    public static let libraryToolbarRoom: CGFloat = 104
    public static let libraryMenuWidth: CGFloat = 56
    public static var libraryListMin: CGFloat { max(libraryToolbarRoom + 2 * librarySwitchWidth + libraryMenuWidth, 2 * (libraryTileLeast + pageMargin) + libraryTileGap) }
    public static let libraryPaneRoom: CGFloat = 120
    public static let librarySidebarInset: CGFloat = 8
    public static let libraryToolbarInset: CGFloat = 4
    public static var libraryTitleLead: CGFloat { libraryMargin + pageTileBleed - libraryToolbarInset }
    public static let libraryToolbarItemGap: CGFloat = 15
    public static var libraryActionsTrail: CGFloat { libraryMargin + pageTileBleed - libraryToolbarItemGap }
    public static let libraryPinchStep: CGFloat = 0.1
    public static var libraryListMax: CGFloat { 3 * libraryTile + 2 * libraryTileGap + 2 * pageMargin }
    public static var libraryDetailsMax: CGFloat { 2 * libraryListMax }
    public static var libraryPanelSize: CGSize { CGSize(width: panelWidth, height: windowHeight - 2 * halo) }
    public static var libraryWindowMinSize: CGSize {
        CGSize(width: LibraryColumns.windowWidths.lowerBound, height: settingsWindowMinSize.height)
    }
    public static var libraryWindowSize: CGSize {
        CGSize(width: libraryWindowMinSize.width + libraryListMin, height: libraryToolbar + libraryPanelSize.height + libraryTop + libraryMargin)
    }
    public static let libraryDetailsLeast: CGFloat = 320
    public static var libraryDetailsMin: CGFloat { max(libraryDetailsLeast, width(columns: SpotSize.large.columns) + 2 * (pageFormInset + pageTileBleed)) }
    public static let libraryToolbar: CGFloat = 52
    public static let libraryRowPadding: CGFloat = 8
    public static let libraryRowGap: CGFloat = 2
    public static let libraryListIcon: CGFloat = 22
    public static let libraryListRow: CGFloat = libraryListIcon
    public static let libraryDot: CGFloat = 7
    public static let libraryHeadTop: CGFloat = 14
    public static let libraryHeadCountInset: CGFloat = 13
    public static let libraryHeroGap: CGFloat = 20
    public static let libraryStageDash: CGFloat = 4
    public static let libraryOverviewPicks = 3
    public static let libraryNewPicks = 4
    public static let librarySearchPicks = 5
    public static let libraryRowRadius: CGFloat = 8
    public static let librarySwitchWidth: CGFloat = 36
    public static let scrollFadeDistance = 24.0
    public static let textLeading: CGFloat = 3
    public static let textLineGap: CGFloat = 1

    public static let toastMargin: CGFloat = 16
    public static let toastMaxWidth: CGFloat = 560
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
    public static var attachmentQuietRadius: CGFloat { attachmentIconRadius * attachmentQuietScale }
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
    public static var detailsContentHeight: CGFloat { detailsHeight(lines: detailsLineLimit) - detailsTop - detailsFoot }

    static func lines(of text: String, size: Double, room: CGFloat) -> Int {
        max(1, Int((CGFloat(text.count) * CGFloat(size) * glyphWidthShare / room).rounded(.up)))
    }

    public static func detailsLines(of text: String, besidePicture: Bool = false) -> Int {
        guard !text.isEmpty else { return besidePicture ? 1 : 0 }
        return min(detailsLineLimit, lines(of: text, size: layout.type.body, room: detailsWidth - glyph - fieldTextGap))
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
        let room = panelWidth - 2 * padding - glyph - fieldTextGap + attachmentSpreadGap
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
    public static let menuBarTint = 0.2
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
    public static let playgroundEditorMin: CGFloat = 320
    public static let playgroundStageMin: CGFloat = 380
    public static let playgroundHeaderPadding: CGFloat = 16
    public static let playgroundGutterWidth: CGFloat = 36
    public static let playgroundGutterGap: CGFloat = 8
    public static let playgroundEditorInset = CGSize(width: 8, height: 12)
    public static let settingsWindowMinSize = CGSize(width: settingsSidebarMax + settingsPageMinWidth, height: 460)
    public static let settingsSidebarIdeal: CGFloat = 220
    public static let settingsSidebarMax: CGFloat = 240
    public static let settingsPageMinWidth: CGFloat = 440
    public static let settingsPagePadding: CGFloat = 24
    public static let settingsCompactTile: CGFloat = 32
    public static let settingsCompactGap: CGFloat = 12
    public static let settingsCompactPadding: CGFloat = 4
    public static let settingsHeadingGap: CGFloat = 20
    public static let settingsAccountTile: CGFloat = 28
    public static let settingsAccountInset: CGFloat = 10
    public static let settingsFormWidth: CGFloat = 640
    public static let pageMargin: CGFloat = 20
    public static let pageHeader: CGFloat = 52
    public static let pageSearch: CGFloat = 28
    public static let pageFormInset: CGFloat = 20
    public static let pageToolbarTitleGap: CGFloat = 12
    public static let settingsBarFade: CGFloat = 14
    public static let settingsSectionTile: CGFloat = 20
    public static let settingsRowTile: CGFloat = 24
    public static let settingsTileNudges: [String: CGSize] = ["hand.tap": CGSize(width: -0.0125, height: -0.04)]

    public static func settingsTileNudge(of symbol: String, box: CGFloat) -> CGSize {
        guard let share = settingsTileNudges[symbol] else { return .zero }
        return CGSize(width: share.width * box, height: share.height * box)
    }
    public static let settingsFoundTile: CGFloat = 24
    public static let settingsPlaceMinWidth: CGFloat = 132
    public static let settingsPlaceHeight: CGFloat = 104
    public static let settingsPlaceRadius: CGFloat = 10
    public static let settingsPlaceScale: CGFloat = 0.55
    public static let settingsPlaceFieldWidth: CGFloat = 220
    public static let settingsPlaceSymbol: CGFloat = 8
    public static let settingsPlaceWindowIcon: CGFloat = 20
    public static let settingsPlaceLineInset: CGFloat = 10
    public static let settingsPlaceTyped = 3
    public static let settingsPlaceItems = 2
    public static let settingsInfoWidth: CGFloat = 240
    public static let settingsInfoPadding: CGFloat = 12
    public static let settingsHeroGap: CGFloat = 8
    public static let settingsEmptyPadding: CGFloat = 24
    public static let settingsDisclosure: CGFloat = 12
    public static let settingsFormHeight: CGFloat = 360
    public static let settingsKeySide: CGFloat = 30
    public static let settingsNotePadding: CGFloat = 12
    public static let settingsKeyGap: CGFloat = 5
    public static let settingsKeyRadius: CGFloat = 6
    public static let settingsKeyIcon: CGFloat = 14
    public static var settingsKeyIconShift: CGFloat { settingsKeyIcon / 3 }
    public static let settingsKeyStagger: CGFloat = 12
    public static let settingsSpaceWidth: CGFloat = 180
    public static var settingsShiftWidth: CGFloat { settingsKeySide + settingsKeyStagger * 3 - settingsKeyGap }
    public static let settingsModifierWidth: CGFloat = 44
    public static let settingsTileCorner: CGFloat = 0.26
    public static let settingsTileRim: CGFloat = 0.5
    public static let settingsTileShadowRadius: CGFloat = 0.5
    public static let settingsTileShadowDrop: CGFloat = 0.5
    public static let settingsTileFarShadowRadius: CGFloat = 1.5
    public static let settingsTileFarShadowDrop: CGFloat = 1
    public static let settingsTileGlyphShadowRadius: CGFloat = 1
    public static let settingsTileGlyphShadowDrop: CGFloat = 0.5
    public static let settingsTileLightEnd: CGFloat = 0.55
    public static let settingsBadge: CGFloat = 18
    public static let settingsRowGap: CGFloat = 10
    public static let settingsRim: CGFloat = 0.5
    public static let settingsGroupGap: CGFloat = 8
    public static let settingsTitleGap: CGFloat = 4
    public static let settingsLineGap: CGFloat = 1
    public static let settingsTrailingGap: CGFloat = 8
    public static let settingsValueGap: CGFloat = 12
    public static let settingsRecordHeight: CGFloat = 22
    public static let settingsRecordWidth: CGFloat = 132
    public static let settingsRecordRing: CGFloat = 1
    public static let settingsRecordClear: CGFloat = 5
    public static let settingsRecordCorner: CGFloat = 5
    public static let settingsFieldWidth: CGFloat = 220
    public static let settingsTableHeight: CGFloat = 120
    public static let settingsTableButton: CGFloat = 22
    public static let settingsUseGap: CGFloat = 6
    public static let settingsLookWallShare: CGFloat = 1.0 / 3
    public static let settingsLookChip: CGFloat = 32
    public static let settingsLookChipPadding: CGFloat = 12
    public static let settingsLookSwatch: CGFloat = 16
    public static var settingsLookSwatchRim: CGFloat { settingsLookSwatch / 4 }
    public static let settingsLookPictureScale: CGFloat = 2
    public static let settingsLookWords: CGFloat = 6
    public static let settingsLookRing: CGFloat = 2
    public static let settingsLookColumns = 4
    public static let settingsLookDash: [CGFloat] = [5, 4]
    public static let settingsWishLines = 3
    public static let settingsSheetWidth: CGFloat = 460
    public static let settingsSheetPadding: CGFloat = 24
    public static let settingsSheetGap: CGFloat = 14
    public static let settingsSheetTop: CGFloat = 6
    public static let settingsWordsGapX: CGFloat = 24
    public static let settingsWordsGapY: CGFloat = 8
    public static let settingsWordsNumber: CGFloat = 18
    public static let settingsPhraseHeight: CGFloat = 76
    public static let settingsPhrasePadding: CGFloat = 6
    public static let settingsPhraseCorner: CGFloat = 7
    public static let settingsDot: CGFloat = 7

    public static let builtIn = Theme.Layout()
    public static let windowFooterGap: CGFloat = builtIn.space.columnGap
    public static let windowFooterPadding: CGFloat = builtIn.space.padding
    public static let windowRowPadding: CGFloat = 10

    public static let emblemSide: CGFloat = 26
    public static let publisherPillGap: CGFloat = 5

    public static let storeMarkerWidth: CGFloat = 18

    public static let readmeWidth: CGFloat = 520
    public static let readmeBlockGap: CGFloat = 12
    public static let readmeLineGap: CGFloat = 4
    public static let readmeMarkerWidth: CGFloat = 18
    public static let readmeQuoteBar: CGFloat = 3
    public static let readmeCodePadding: CGFloat = 8
    public static let readmeCodeRadius: CGFloat = 4
    public static let readmeTableGap: CGFloat = 16
    public static let readmeMediaHeight: CGFloat = 240
    public static let readmeLinkDrop: CGFloat = 2
    public static let readmeLinkLine: CGFloat = 1

    public static let storeTilePadding: CGFloat = 12
    public static let pageTileRadius: CGFloat = 14
    public static let storeTileLineGap: CGFloat = 4
    public static let pageTileGap: CGFloat = 12
    public static let pageTileColumns = 2
    public static let settingsTypeSegments = 5
    public static let settingsMenuFooterLines = 2
    public static let settingsExplainerIcon: CGFloat = 52
    public static let settingsFactSymbol: CGFloat = 28
    public static let storePreviewWidth: CGFloat = 240
    public static let storePreviewHeight: CGFloat = 84
    public static var libraryStageAspect: CGFloat { width(columns: SpotSize.wide.columns) / height(rows: SpotSize.wide.rows) }
    public static func libraryStage(width: CGFloat) -> CGFloat { (width - 2 * storeTilePadding) / libraryStageAspect + 2 * storeTilePadding }
    public static let libraryStageIcon: CGFloat = 64
    public static let libraryTile: CGFloat = 190
    public static let libraryTileLeast: CGFloat = 124
    public static let libraryTileGap: CGFloat = 12
    public static let libraryTileRing: CGFloat = 2
    public static let librarySlotRing: CGFloat = 1
    public static let librarySlotDash: CGFloat = 2
    public static let librarySlotInset: CGFloat = 4
    public static let librarySlotOfferWidth: CGFloat = 240
    public static let librarySlotOfferHeight: CGFloat = 260
    public static let pageTileBleed: CGFloat = 10
    public static let storeMarkGap: CGFloat = 2
    public static let storeMarkPadding: CGFloat = 6
    public static let cornerWordPadding: CGFloat = 6
    public static let headingFace = 24.0
    public static let leadFace = 15.0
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
    public static let accountCardCorner: CGFloat = 16
    public static let accountCardRing: CGFloat = 1.5
    public static let accountCardWidth: CGFloat = 320
    public static let accountCardHeight: CGFloat = 200
    public static let accountCheckPause: Duration = .milliseconds(300)
    public static let chopMarkShadow: CGFloat = 5
    public static let chopMarkShadowDrop: CGFloat = 2
    public static let chopRowGap: CGFloat = 14
    public static let chopHalfTurn = 180.0
    public static let chopFlipSwitch = 0.5
    public static let chopLineGap: CGFloat = 4
    public static let chopShadow: CGFloat = 12
    public static let chopShadowDrop: CGFloat = 6
    public static let chopSealShare: CGFloat = 0.3
    public static let chopMarkShare: CGFloat = 0.37
    public static let chopSealReach: CGFloat = 0.2
    public static let chopSealRoom: CGFloat = 0.6
    public static let chopSealRim: CGFloat = 0.04
    public static let chopSymbolCanvas: CGFloat = 256
    public static let chopSymbolShare: CGFloat = 0.65
    public static let chopBarrelSide: CGFloat = 18
    public static let chopBarrelLanePad: CGFloat = 8
    public static let chopBarrelLaneGap: CGFloat = 6
    public static let chopBarrelStepShare: CGFloat = 0.92
    public static let chopBarrelFloorShare: CGFloat = 0.3
    public static let chopBarrelLead: CGFloat = 10
    public static let chopBarrelStretch = 0.35
    public static let chopBarrelSlop: CGFloat = 3
    public static let chopBarrelCloser = 0.75
    public static let chopBarrelFadeStart = 5.0
    public static let chopBarrelFadeEnd = 6.0
    public static let chopBarrelLinesHeight: CGFloat = 56
    public static let chopBarrelLines = 2
    public static let chopReleaseSide: CGFloat = 28
    public static let chopFactSide: CGFloat = 18
    public static let chopTimelinePad: CGFloat = 6
    public static let chopTimelineDash: CGFloat = 3
    public static let chopBarrelLinesFade = 0.3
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
