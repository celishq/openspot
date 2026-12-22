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
        return wordRect(width: Self.width(of: get)).insetBy(dx: -SpotTokens.hubRowPadding, dy: -SpotTokens.hubRowGap).offsetBy(dx: -SpotTokens.hubRowPadding, dy: 0)
    }

    func draw() {
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        let bounds = CGRect(origin: .zero, size: size)
        let outline = NSBezierPath(cgPath: shape.path(in: bounds).cgPath)
        NSGraphicsContext.saveGraphicsState()
        outline.addClip()
        NSColor(SpotTheme.hubTileFace.color).setFill()
        bounds.fill()
        drawStage()
        if look.isLifted { drawSlot() }
        NSGraphicsContext.restoreGraphicsState()
        if look.isPicked { stroke(shape, width: SpotTokens.hubTileRing, colour: NSColor(SpotTheme.settingsSelection)) }
        let marks = drawMark()
        let words = room
        draw(title(tile.title), in: CGRect(x: words.minX, y: words.minY, width: max(0, marks - words.minX), height: Self.words.title))
        let line = words.minY + Self.words.title + SpotTokens.hubRowGap
        draw(text(tile.line, font: SpotType.tileLine, colour: .secondaryLabelColor, wraps: true), in: CGRect(x: words.minX, y: line, width: words.width, height: max(0, words.maxY - line)))
    }

    private var room: CGRect {
        let padding = SpotTokens.storeTilePadding
        return CGRect(x: padding, y: stage.maxY + padding, width: size.width - 2 * padding, height: size.height - stage.maxY - 2 * padding)
    }

    private var get: NSAttributedString {
        text(HubMark.get.title, font: SpotType.tileMark, colour: NSColor(SpotTheme.settingsSelection))
    }

    private func drawStage() {
        guard let spot = tile.spot else { return }
        let tint = NSColor(spot.pictureIcon == nil ? SpotTheme.settingsSpot(spot.id, symbol: spot.symbol) : SpotTheme.ink.color)
        NSGradient(starting: tint.withAlphaComponent(tint.alphaComponent * SpotTheme.hubStageTop), ending: tint.withAlphaComponent(tint.alphaComponent * SpotTheme.hubStageBottom))?.draw(in: stage, angle: 90)
    }

    private func drawSlot() {
        guard let fit = tile.size.map({ CardFit(size: $0, onStage: stage.size) }) else { return }
        NSColor(SpotTheme.ink.opacity(SpotTheme.track).color).setFill()
        NSBezierPath(cgPath: SpotRoundShape(radius: fit.corner).path(in: fit.rect).cgPath).fill()
    }

    private func stroke(_ shape: SpotRoundShape, width: CGFloat, colour: NSColor) {
        let path = NSBezierPath(cgPath: shape.inset(by: width / 2).path(in: CGRect(origin: .zero, size: size)).cgPath)
        path.lineWidth = width
        colour.setStroke()
        path.stroke()
    }

    private func drawMark() -> CGFloat {
        let edge = drawStateMark()
        guard let level = tile.level else { return edge }
        return draw(symbol: level.symbol, before: edge) - SpotTokens.pageGroupGap
    }

    private func drawStateMark() -> CGFloat {
        if let area = getArea {
            NSColor(SpotTheme.ink.opacity(SpotTheme.fill).color).setFill()
            NSBezierPath(cgPath: Capsule().path(in: area).cgPath).fill()
            draw(get, in: area.insetBy(dx: SpotTokens.hubRowPadding, dy: SpotTokens.hubRowGap))
            return area.minX - SpotTokens.pageGroupGap
        }
        var edge = room.maxX
        switch tile.mark {
        case .off: edge = draw(note: tile.mark?.title ?? "", before: edge)
        case .needsYou: edge = drawBadge()
        case .installed, .update, .changed: edge = draw(symbol: tile.mark?.symbol ?? "", before: edge)
        case .running:
            let dot = markRect(width: SpotTokens.hubDot, height: SpotTokens.hubDot)
            NSColor(SpotTheme.settingsDone).setFill()
            NSBezierPath(ovalIn: dot).fill()
            edge = dot.minX
        case .get, nil: break
        }
        if tile.isOffPanel {
            if edge < room.maxX { edge -= SpotTokens.hubRowPadding }
            edge = draw(note: "Off panel", before: edge)
        }
        return edge < room.maxX ? edge - SpotTokens.pageGroupGap : edge
    }

    private func draw(note words: String, before edge: CGFloat) -> CGFloat {
        let note = text(words, font: SpotType.tileMark, colour: .secondaryLabelColor)
        let width = Self.width(of: note)
        draw(note, in: wordRect(width: width).offsetBy(dx: edge - room.maxX, dy: 0))
        return edge - width
    }

    private func drawBadge() -> CGFloat {
        let badge = markRect(width: SpotTokens.pageBadge, height: SpotTokens.pageBadge)
        NSColor(SpotTheme.settingsBadge).setFill()
        NSBezierPath(ovalIn: badge).fill()
        let sign = text("!", font: SpotType.tileBadge, colour: NSColor(SpotTheme.settingsBadgeInk))
        let width = Self.width(of: sign)
        draw(sign, in: CGRect(x: badge.midX - width / 2, y: badge.midY - Self.words.line / 2, width: width, height: Self.words.line))
        return badge.minX
    }

    private func draw(symbol name: String, before edge: CGFloat) -> CGFloat {
        let look = NSImage.SymbolConfiguration(pointSize: SpotType.scaleCaption, weight: .medium).applying(.init(hierarchicalColor: .secondaryLabelColor))
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(look) else { return edge }
        let rect = markRect(width: symbol.size.width, height: symbol.size.height).offsetBy(dx: edge - room.maxX, dy: 0)
        symbol.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        return rect.minX
    }

    private func markRect(width: CGFloat, height: CGFloat) -> CGRect {
        CGRect(x: room.maxX - width, y: room.minY + (Self.words.title - height) / 2, width: width, height: height)
    }

    private func wordRect(width: CGFloat) -> CGRect {
        CGRect(x: room.maxX - width, y: room.minY + (SpotType.tileTitle.ascender - SpotType.tileMark.ascender).rounded(), width: width, height: Self.words.line)
    }

    private func title(_ words: String) -> NSAttributedString {
        text(words, font: SpotType.tileTitle, colour: .labelColor)
    }

    private func text(_ words: String, font: NSFont, colour: NSColor, wraps: Bool = false) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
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
