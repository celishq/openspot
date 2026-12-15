import AppKit
import OpenspotCore

final class HubTileCell: NSView {
    private let print = HubTileLayer()
    private let card = HubTileLayer()
    private var face: HubTileFace?
    private var look = HubTileLook()
    private var place = CGRect.zero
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

    func show(_ next: HubTileFace, look nextLook: HubTileLook, at frame: CGRect) {
        let isStale = next != face || nextLook != look || frame.size != place.size
        if next != face {
            face = next
            toolTip = next.hint
            setAccessibilityLabel(next.title)
            setAccessibilityValue(next.spoken)
            setAccessibilityCustomActions(next.mark == .get ? [NSAccessibilityCustomAction(name: HubMark.get.title) { [get] in
                get(next.id)
                return true
            }] : [])
        }
        take(nextLook)
        if frame != place {
            place = frame
            self.frame = frame
            print.frame = CGRect(origin: .zero, size: frame.size)
        }
        if isStale { redraw() }
    }

    func show(_ image: HubTileImage?, stage: CGSize) {
        card.contents = image?.image
        guard let image else { return }
        let grown = CGSize(width: image.size.width.rounded(.up), height: image.size.height.rounded(.up))
        card.frame = CGRect(x: 0, y: 0, width: grown.width * stage.width / image.size.width, height: grown.height * stage.height / image.size.height)
    }

    func mark(_ next: HubTileLook) {
        guard next != look else { return }
        take(next)
        redraw()
    }

    private func take(_ next: HubTileLook) {
        look = next
        card.isHidden = next.isLifted
    }

    func redraw() {
        guard let face else { return }
        print.show(face, size: place.size, look: look, in: effectiveAppearance)
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        guard let scale = window?.backingScaleFactor, scale != print.contentsScale else { return }
        print.contentsScale = scale
        redraw()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        redraw()
    }

    override func accessibilityPerformPress() -> Bool {
        guard let face else { return false }
        pick(face.id)
        return true
    }
}
