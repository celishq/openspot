import AppKit
import OpenspotCore

final class HubTileCell: NSView {
    private let print = HubTileLayer()
    private let card = HubTileLayer()
    private var face: HubTileFace?
    var pick: (String) -> Void = { _ in }
    var get: (String) -> Void = { _ in }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        layer?.addSublayer(print)
        layer?.addSublayer(card)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    func show(_ next: TilePicture<HubTilePrint>, at frame: CGRect) {
        let drawn = next.subject
        if drawn.face != face {
            face = drawn.face
            toolTip = drawn.face.hint
            setAccessibilityLabel(drawn.face.title)
            setAccessibilityValue(drawn.face.spoken)
            setAccessibilityCustomActions(drawn.face.mark == .get ? [NSAccessibilityCustomAction(name: HubMark.get.title) { [get, id = drawn.face.id] in
                get(id)
                return true
            }] : [])
        }
        card.isHidden = drawn.look.isLifted
        if frame != self.frame { self.frame = frame }
        let pixels = CGSize(width: CGFloat(next.image.width), height: CGFloat(next.image.height))
        let scale = window?.backingScaleFactor ?? 1
        print.frame = CGRect(x: 0, y: 0, width: pixels.width / scale, height: pixels.height / scale)
        print.contents = next.image
    }

    func show(_ image: TilePicture<HubTileCard>?, stage: CGSize) {
        card.contents = image?.image
        guard let image else { return }
        let grown = CGSize(width: image.size.width.rounded(.up), height: image.size.height.rounded(.up))
        card.frame = CGRect(x: 0, y: 0, width: grown.width * stage.width / image.size.width, height: grown.height * stage.height / image.size.height)
    }

    override func accessibilityPerformPress() -> Bool {
        guard let face else { return false }
        pick(face.id)
        return true
    }
}
