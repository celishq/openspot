import AppKit

final class SpotSegmentedControl: NSSegmentedControl {
    private var measured: NSSize?

    override func viewWillDraw() {
        super.viewWillDraw()
        guard intrinsicContentSize != measured else { return }
        measured = intrinsicContentSize
        invalidateIntrinsicContentSize()
    }
}
