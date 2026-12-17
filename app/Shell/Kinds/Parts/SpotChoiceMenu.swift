import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotChoiceMenu {
    static func popUp(options: [SpotPart.Option], icons: [String: NSImage], value: String?, over rect: CGRect, choose: (String) -> Void) {
        guard let window = NSApp.currentEvent?.window ?? NSApp.keyWindow, let content = window.contentView else { return }
        let cell = NSPopUpButtonCell(textCell: "", pullsDown: false)
        cell.autoenablesItems = false
        for option in options {
            cell.addItem(withTitle: option.title)
            cell.lastItem?.representedObject = option.id
            cell.lastItem?.image = icons[option.id]
        }
        let chosen = options.firstIndex { $0.id == value } ?? 0
        cell.selectItem(at: chosen)
        let frame = NSRect(x: rect.minX, y: content.isFlipped ? rect.minY : content.bounds.height - rect.maxY, width: rect.width, height: rect.height)
        cell.performClick(withFrame: frame, in: content)
        guard cell.indexOfSelectedItem != chosen, let id = cell.selectedItem?.representedObject as? String else { return }
        choose(id)
    }

    static func icons(of options: [SpotPart.Option]) async -> [String: NSImage] {
        var icons: [String: NSImage] = [:]
        for option in options {
            icons[option.id] = switch option.icon {
            case .file(let path): await SpotIconStore.shared.native(path, pixels: SpotTokens.choiceMenuPixels).map(bodied)
            case .image(let path): await SpotIconStore.shared.image(.image(path)).map(bodied)
            case .symbol(let name): NSImage(systemSymbolName: name, accessibilityDescription: nil)
            case .logo(let logo): await tile(of: logo)
            default: nil
            }
        }
        return icons
    }

    private static func tile(of logo: Logo) async -> NSImage? {
        let side = SpotTokens.choiceMenuIcon
        _ = await SpotIconStore.shared.sharp(logo.art, pixels: Int(side * SpotTokens.pictureScale))
        let renderer = ImageRenderer(content: LogoTile(logo: logo, side: side))
        renderer.scale = SpotTokens.pictureScale
        return renderer.nsImage
    }

    private static func bodied(_ picture: CGImage) -> NSImage {
        let side = SpotTokens.choiceMenuIcon
        let whole = side / IconBody.share
        let frame = CGRect(x: 0, y: 0, width: side, height: side).insetBy(dx: (side - whole) / 2, dy: (side - whole) / 2)
        return NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
            NSGraphicsContext.current?.cgContext.draw(picture, in: frame)
            return true
        }
    }
}
