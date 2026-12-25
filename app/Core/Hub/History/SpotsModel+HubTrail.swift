import Foundation

extension SpotsModel {
    public func goBack() {
        asOnePress {
            revealingPane { hub.goBack() }
        }
    }

    public func goForward() {
        asOnePress {
            revealingPane { hub.goForward() }
        }
    }
}
