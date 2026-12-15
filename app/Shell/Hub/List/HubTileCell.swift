import AppKit
import OpenspotCore

final class HubTileCell: NSView {
    private let print = HubTileLayer()
    private var face: HubTileFace?
    private var isPicked = false
    private var place = CGRect.zero
    var pick: (String) -> Void = { _ in }
    var get: (String) -> Void = { _ in }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        layer?.addSublayer(print)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    func show(_ next: HubTileFace, isPicked nextPicked: Bool, at frame: CGRect) {
        let isStale = next != face || nextPicked != isPicked || frame.size != place.size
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
        isPicked = nextPicked
        if frame != place {
            place = frame
            self.frame = frame
            print.frame = CGRect(origin: .zero, size: frame.size)
        }
        if isStale { redraw() }
    }

    func mark(isPicked next: Bool) {
        guard next != isPicked else { return }
        isPicked = next
        redraw()
    }

    func redraw() {
        guard let face else { return }
        print.show(face, size: place.size, isPicked: isPicked, in: effectiveAppearance)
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
