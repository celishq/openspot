import Foundation

extension SpotsModel {
    public func show(tab: HubTab) {
        asOnePress {
            hub.show(tab)
        }
    }
}
