import XCTest
@testable import OpenspotCore

final class ClassStyleTests: XCTestCase {
    func testLayoutClassesChooseHowABoxPlacesItsChildren() {
        XCTAssertNil(Style(classes: "").arrangement)
        XCTAssertEqual(Style(classes: "flex-row").arrangement, .row)
        XCTAssertEqual(Style(classes: "flex-col").arrangement, .column)
        XCTAssertEqual(Style(classes: "relative").arrangement, .layers)
        XCTAssertEqual(Style(classes: "flex-row flex-col").arrangement, .column)

        let grid = Style(classes: "grid grid-cols-3 col-span-2 row-span-6")
        XCTAssertEqual(grid.arrangement, .grid)
        XCTAssertEqual(grid.columns, 3)
        XCTAssertEqual(grid.columnSpan, 2)
        XCTAssertEqual(grid.rowSpan, 6)
        XCTAssertEqual(Style(classes: "grid-cols-12").columns, 12)
        XCTAssertEqual(Style(classes: "col-span-12").columnSpan, 12)

        let layer = Style(classes: "absolute inset-0")
        XCTAssertTrue(layer.isAbsolute)
        XCTAssertEqual(layer.pins, [.top, .right, .bottom, .left])
        XCTAssertEqual(Style(classes: "top-0 left-0").pins, [.top, .left])

        XCTAssertEqual(Style(classes: "hidden").isHidden, true)
        XCTAssertEqual(Style(classes: "hidden flex").isHidden, false)
    }

    func testAHairlineIsTheHeightOfADivider() {
        XCTAssertEqual(Style(classes: "h-px").height, .line)
        XCTAssertEqual(Style.Length.line.points(of: 100), SpotTokens.dividerHeight)
    }

    func testAlignmentClassesPlaceTheChildrenOnBothAxes() {
        let style = Style(classes: "items-center justify-between self-end")
        XCTAssertEqual(style.items, .center)
        XCTAssertEqual(style.justify, .between)
        XCTAssertEqual(style.alignSelf, .end)
        XCTAssertEqual(Style(classes: "items-stretch justify-start self-start").items, .stretch)
    }

    func testASpaceStepIsTheSpacingUnitTimesTheStep() {
        let style = Style(classes: "p-3 px-0.5 pt-96 gap-x-2 gap-y-12")
        XCTAssertEqual(style.padding[.top], .steps(96))
        XCTAssertEqual(style.padding[.bottom], .steps(3))
        XCTAssertEqual(style.padding[.left], .steps(0.5))
        XCTAssertEqual(style.padding[.right], .steps(0.5))
        XCTAssertEqual(style.columnGap, .steps(2))
        XCTAssertEqual(style.rowGap, .steps(12))
        XCTAssertEqual(Style.Length.steps(3).points(of: 100), 3 * SpotTokens.spaceUnit)
        XCTAssertEqual(Style(classes: "gap-3").columnGap, .steps(3))
        XCTAssertEqual(Style(classes: "gap-3").rowGap, .steps(3))
    }

    func testAMeasuredSpaceKeepsItsOwnValue() {
        let style = Style(classes: "gap-inner py-section")
        XCTAssertEqual(style.columnGap?.points(of: 0), SpotTokens.partGap)
        XCTAssertEqual(style.rowGap?.points(of: 0), SpotTokens.partGap)
        XCTAssertEqual(style.padding[.top]?.points(of: 0), SpotTokens.partGroupGap)
        XCTAssertEqual(style.padding[.bottom]?.points(of: 0), SpotTokens.partGroupGap)
        XCTAssertNil(style.padding[.left])
    }

    func testSizeClassesTakeTheScaleTheWholeAndAShare() {
        let style = Style(classes: "w-1/3 h-full min-w-4 max-w-96 grow shrink-0 aspect-square")
        XCTAssertEqual(style.width?.points(of: 300), 100)
        XCTAssertEqual(style.height, .full)
        XCTAssertEqual(style.minWidth, .steps(4))
        XCTAssertEqual(style.maxWidth, .steps(96))
        XCTAssertEqual(style.grows, true)
        XCTAssertEqual(style.shrinks, false)
        XCTAssertTrue(style.isSquare)

        let square = Style(classes: "size-8 w-full")
        XCTAssertEqual(square.width, .full)
        XCTAssertEqual(square.height, .steps(8))
    }

    func testWordColourAndShapeClassesNameTheLooksOfTheTheme() {
        let words = Style(classes: "font-section font-semibold text-right truncate line-clamp-2 tabular-nums")
        XCTAssertEqual(words.font, .section)
        XCTAssertEqual(Style(classes: "font-heading").font, .heading)
        XCTAssertEqual(Style(classes: "font-display").font, .display)
        XCTAssertEqual(Style(classes: "font-subheading").font, .lead)
        XCTAssertEqual(words.weight, .semibold)
        XCTAssertEqual(words.textAlignment, .right)
        XCTAssertTrue(words.truncates)
        XCTAssertEqual(words.lineLimit, 2)
        XCTAssertTrue(words.tabularNumbers)
        XCTAssertTrue(Style(classes: "line-clamp-2 text-fit").fitsText)
        XCTAssertFalse(words.fitsText)

        let colour = Style(classes: "text-secondary bg-tile backdrop-blur opacity-45")
        XCTAssertEqual(colour.ink, .secondary)
        XCTAssertEqual(colour.fill, .tile)
        XCTAssertEqual(Style(classes: "bg-inset").fill, .well)
        XCTAssertEqual(Style(classes: "bg-track").fill, .track)
        XCTAssertTrue(colour.blursBackdrop)
        XCTAssertEqual(colour.opacity, 0.45)
        XCTAssertEqual(Style(classes: "bg-transparent").fill, .transparent)

        let shape = Style(classes: "rounded-inner border overflow-hidden")
        XCTAssertEqual(shape.corner, .inner)
        XCTAssertTrue(shape.hasBorder)
        XCTAssertTrue(shape.clips)
    }

    func testACurrentFillTakesTheColourOfTheBlockAtAShare() {
        XCTAssertEqual(Style(classes: "bg-current").fill, .current(1))
        XCTAssertEqual(Style(classes: "bg-current/15").fill, .current(0.15))
        XCTAssertEqual(Style(classes: "bg-current/0").fill, .current(0))
        XCTAssertEqual(Style(classes: "bg-current/12").unknown, ["bg-current/12"])
        XCTAssertEqual(Style(classes: "bg-current/").unknown, ["bg-current/"])
    }

    func testACurrentBorderTakesTheColourOfTheBlock() {
        XCTAssertTrue(Style(classes: "border border-current").bordersCurrent)
        XCTAssertTrue(Style(classes: "border border-current").hasBorder)
        XCTAssertFalse(Style(classes: "border").bordersCurrent)
        XCTAssertTrue(Style(classes: "large:border-current").resolved(for: Style.Variant.card(.large)).bordersCurrent)
    }

    func testWordsOnASolidToneFillTakeTheInkOnTheFillUnlessAClassNamesOne() {
        for fill in ["bg-accent", "bg-good", "bg-warn", "bg-bad"] {
            XCTAssertEqual(Style(classes: fill).wordsInk, .onFill, fill)
            XCTAssertEqual(Style(classes: "\(fill) text-primary").wordsInk, .ink, fill)
        }
        XCTAssertNil(Style(classes: "bg-tile").wordsInk)
        XCTAssertNil(Style(classes: "bg-current").wordsInk)
        XCTAssertEqual(Style(classes: "text-secondary").wordsInk, .secondary)
        XCTAssertEqual(Style(classes: "hover:bg-bad").resolved(for: [.hover]).wordsInk, .onFill)
    }

    func testUppercaseSetsTheWordsInCapitals() {
        XCTAssertTrue(Style(classes: "uppercase").isUppercase)
        XCTAssertFalse(Style(classes: "").isUppercase)
        XCTAssertTrue(Style(classes: "card:uppercase").resolved(for: [.card]).isUppercase)
    }

    func testAPrefixKeepsAClassForItsPlaceSizeStateOrAppearance() {
        let style = Style(classes: "p-3 card:p-0 card:hover:hidden dark:text-accent wide:flex-row")
        XCTAssertEqual(style.padding[.top], .steps(3))
        XCTAssertNil(style.isHidden)
        XCTAssertEqual(style.variants[[.card]]?.padding[.top], .steps(0))
        XCTAssertEqual(style.variants[[.hover, .card]]?.isHidden, true)
        XCTAssertEqual(style.variants[[.dark]]?.ink, .accent)
        XCTAssertEqual(style.variants[[.wide]]?.arrangement, .row)
        XCTAssertTrue(style.unknown.isEmpty)
    }

    func testAnUnknownClassIsSkippedAndKept() {
        let style = Style(classes: "p-3 w-[120px] p-13 gap-full grid-cols-13 tall:p-2 card:glow bg-[#ff0000] text-purple")
        XCTAssertEqual(style.unknown, ["w-[120px]", "p-13", "gap-full", "grid-cols-13", "tall:p-2", "card:glow", "bg-[#ff0000]", "text-purple"])
        XCTAssertEqual(style.padding[.top], .steps(3))
        XCTAssertTrue(style.variants.isEmpty)
    }

    func testEachDistinctClassStringParsesOnceAndTheCacheKeepsAFewOnly() {
        let cache = StyleCache(limit: 2)
        XCTAssertEqual(cache.style(of: "p-3 gap-2"), Style(classes: "p-3 gap-2"))
        _ = cache.style(of: "p-3 gap-2")
        XCTAssertEqual(cache.count, 1)
        _ = cache.style(of: "p-1")
        _ = cache.style(of: "p-2")
        XCTAssertLessThanOrEqual(cache.count, 2)
    }

    func testAClassForTheSheetOfTheMenuBarHoldsOnlyInItsWindow() {
        let style = Style(classes: "menubar:sheet:hidden")

        XCTAssertEqual(style, Style(classes: "sheet:menubar:hidden"))
        XCTAssertEqual(style.resolved(for: [.sheet, .menubarSheet]).isHidden, true)
        XCTAssertNil(style.resolved(for: [.sheet]).isHidden)
        XCTAssertNil(style.resolved(for: [.menubar]).isHidden)
        XCTAssertEqual(style.unknown, [])
    }
}
