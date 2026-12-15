import AppKit

extension NSGlassEffectView {
    func hideGlass() {
        guard let content = contentView else { return }
        for part in subviews where !content.isDescendant(of: part) && !part.isHidden {
            part.isHidden = true
        }
    }
}
