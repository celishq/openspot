import AppKit
import OpenspotCore

final class TileCell: NSView {
    private let words = TileLayer()
    private let card = TileLayer()
    private var tile: Tile?
    var pick: (String) -> Void = { _ in }
    var get: (String) -> Void = { _ in }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        layer?.addSublayer(card)
        layer?.addSublayer(words)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    func show(_ next: TilePicture<TileDrawing>, at frame: CGRect) {
        let drawn = next.subject
        if drawn.tile != tile {
            tile = drawn.tile
            toolTip = drawn.tile.hint
            setAccessibilityLabel(drawn.tile.title)
            setAccessibilityValue(drawn.tile.spoken)
            setAccessibilityCustomActions(drawn.tile.mark == .get ? [NSAccessibilityCustomAction(name: HubMark.get.title) { [get, id = drawn.tile.id] in
                get(id)
                return true
            }] : [])
        }
        card.isHidden = drawn.look.isLifted
        if frame != self.frame { self.frame = frame }
        let pixels = CGSize(width: CGFloat(next.image.width), height: CGFloat(next.image.height))
        let scale = window?.backingScaleFactor ?? 1
        words.frame = CGRect(x: 0, y: 0, width: pixels.width / scale, height: pixels.height / scale)
        words.contents = next.image
    }

    func show(_ image: TilePicture<TileCard>?, stage: CGSize) {
        card.contents = image?.image
        guard let image else { return }
        let grown = CGSize(width: image.size.width.rounded(.up), height: image.size.height.rounded(.up))
        card.frame = CGRect(x: 0, y: 0, width: grown.width * stage.width / image.size.width, height: grown.height * stage.height / image.size.height)
    }

    override func accessibilityPerformPress() -> Bool {
        guard let tile else { return false }
        pick(tile.id)
        return true
    }
}
