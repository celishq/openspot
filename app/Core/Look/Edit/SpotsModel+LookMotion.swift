import Foundation

extension SpotsModel {
    public func playLookMotion() {
        asOnePress {
            guard shownPage == .look, !isPlayingLook, !contextMenuOrders.isEmpty else { return }
            isPlayingLook = true
            takeMenuDemo()
        }
    }

    func closeLookMotion() {
        guard isPlayingLook else { return }
        change(.grow(isOpen: false), { menuDemo?.isGrown = false }, completion: { [weak self] in self?.endLookMotion() })
    }

    func endLookMotion() {
        lookMotion.cancel()
        isPlayingLook = false
        takeMenuDemo()
    }
}
