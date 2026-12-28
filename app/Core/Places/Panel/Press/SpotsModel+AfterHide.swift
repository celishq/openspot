import Foundation

extension SpotsModel {
    enum AfterHide {
        case pick(SpotItem, of: Entry)
        case form
    }
}
