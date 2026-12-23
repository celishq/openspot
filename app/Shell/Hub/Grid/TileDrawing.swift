import AppKit
import OpenspotCore
import SwiftUI

@MainActor
struct TileDrawing: @MainActor Equatable {
    let tile: Tile
    let size: CGSize
    let look: TileLook

    static let words = TileLayout.Words(title: lineHeight(of: SpotType.tileTitle), line: lineHeight(of: SpotType.tileLine))

    static func lineWidth(of text: String) -> CGFloat {
        ceil(NSAttributedString(string: text, attributes: [.font: SpotType.tileLine]).size().width)
    }

    var stage: CGRect {
        CGRect(x: 0, y: 0, width: size.width, height: SpotTokens.hubStage(width: size.width))
    }

    var getArea: CGRect? {
        guard tile.mark == .get else { return nil }
        let width = Self.width(of: get) + 2 * SpotTokens.hubRowPadding
        return CGRect(x: footStart(of: width) + levelWidth, y: foot.minY, width: width, height: foot.height)
    }

    func draw() {
        if look.isLifted { drawSlot() }
        if look.isPicked { drawRing() }
        drawMark()
        let name = CGRect(x: 0, y: stage.maxY + SpotTokens.hubTileInset, width: size.width, height: Self.words.title)
        draw(text(tile.title, font: SpotType.tileTitle, colour: .labelColor), in: name)
        if let caption = tile.caption {
            let top = name.maxY + SpotTokens.hubRowGap
            draw(text(caption, font: SpotType.tileLine, colour: .secondaryLabelColor, wraps: true), in: CGRect(x: 0, y: top, width: size.width, height: max(0, foot.minY - SpotTokens.hubTileInset - top)))
        }
        if tile.hasFoot { drawFoot() }
    }

    private var card: (rect: CGRect, corner: CGFloat) {
        if let fit = tile.size.map({ CardFit(size: $0, onStage: stage.size) }) { return (fit.rect, fit.corner) }
        let side = SpotTokens.hubStageIcon
        return (CGRect(x: stage.midX - side / 2, y: stage.midY - side / 2, width: side, height: side), side * SpotTokens.pageTileCorner)
    }

    private var foot: CGRect {
        let height = SpotTokens.hubTileFoot(line: Self.words.line)
        return CGRect(x: 0, y: size.height - height, width: size.width, height: height)
    }

    private var get: NSAttributedString {
        text(HubMark.get.title, font: SpotType.tileMark, colour: NSColor(SpotTheme.settingsSelection))
    }

    private var level: NSImage? {
        tile.level.flatMap { symbol($0.symbol, in: [.secondaryLabelColor]) }
    }

    private var levelWidth: CGFloat {
        level.map { $0.size.width + SpotTokens.hubTileInset } ?? 0
    }

    private func footStart(of width: CGFloat) -> CGFloat {
        ((size.width - levelWidth - width) / 2).rounded()
    }

    private func drawSlot() {
        NSColor(SpotTheme.ink.opacity(SpotTheme.track).color).setFill()
        NSBezierPath(cgPath: SpotRoundShape(radius: card.corner).path(in: card.rect).cgPath).fill()
    }

    private func drawRing() {
        let reach = SpotTokens.hubTileInset - SpotTokens.hubTileRing / 2
        let path = NSBezierPath(cgPath: SpotRoundShape(radius: card.corner + reach).path(in: card.rect.insetBy(dx: -reach, dy: -reach)).cgPath)
        path.lineWidth = SpotTokens.hubTileRing
        NSColor(SpotTheme.settingsSelection).setStroke()
        path.stroke()
    }

    private func drawMark() {
        switch tile.mark {
        case .needsYou: drawBadge("exclamationmark", colour: SpotTheme.settingsBadge)
        case .update: drawBadge("arrow.down", colour: SpotTheme.settingsSelection)
        case .changed: drawBadge("arrow.up", colour: SpotTheme.settingsSelection)
        case .running: fillDisc(side: SpotTokens.hubDot, colour: SpotTheme.settingsDone)
        case .get, .installed, .off, nil: break
        }
    }

    private func drawBadge(_ name: String, colour: Color) {
        let disc = fillDisc(side: SpotTokens.pageBadge, colour: colour)
        guard let sign = symbol(name, in: [NSColor(SpotTheme.settingsBadgeInk)]) else { return }
        draw(sign, at: CGPoint(x: disc.midX - sign.size.width / 2, y: disc.midY - sign.size.height / 2))
    }

    @discardableResult
    private func fillDisc(side: CGFloat, colour: Color) -> CGRect {
        let reach = SpotTokens.pageBadge / 2 - SpotTokens.hubTileInset
        let disc = CGRect(x: card.rect.maxX - reach - side / 2, y: card.rect.minY + reach - side / 2, width: side, height: side)
        NSColor(colour).setFill()
        NSBezierPath(ovalIn: disc).fill()
        return disc
    }

    private func drawFoot() {
        var words: NSAttributedString?
        if let area = getArea {
            NSColor(SpotTheme.ink.opacity(SpotTheme.fill).color).setFill()
            NSBezierPath(cgPath: Capsule().path(in: area).cgPath).fill()
            words = get
        } else if tile.mark == .installed {
            words = text(HubMark.installed.title, font: SpotType.tileMark, colour: .secondaryLabelColor)
        }
        let width = words.map(Self.width) ?? 0
        let start = getArea?.minX ?? footStart(of: width) + levelWidth
        if let level { draw(level, at: CGPoint(x: start - levelWidth, y: foot.midY - level.size.height / 2)) }
        guard let words else { return }
        draw(words, in: CGRect(x: getArea.map { $0.midX - width / 2 } ?? start, y: foot.minY + SpotTokens.hubRowGap, width: width, height: Self.words.line))
    }

    private func symbol(_ name: String, in colours: [NSColor]) -> NSImage? {
        let look = NSImage.SymbolConfiguration(pointSize: SpotType.scaleCaption, weight: .semibold).applying(.init(paletteColors: colours))
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(look)
    }

    private func draw(_ symbol: NSImage, at corner: CGPoint) {
        symbol.draw(in: CGRect(origin: corner, size: symbol.size), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    private func text(_ words: String, font: NSFont, colour: NSColor, wraps: Bool = false) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = wraps ? .byWordWrapping : .byTruncatingTail
        return NSAttributedString(string: words, attributes: [.font: font, .foregroundColor: colour, .paragraphStyle: style])
    }

    private func draw(_ words: NSAttributedString, in rect: CGRect) {
        guard rect.width > 0 else { return }
        words.draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    private static func width(of words: NSAttributedString) -> CGFloat {
        ceil(words.size().width)
    }

    private static func lineHeight(of font: NSFont) -> CGFloat {
        ceil(NSAttributedString(string: "X", attributes: [.font: font]).size().height)
    }
}
