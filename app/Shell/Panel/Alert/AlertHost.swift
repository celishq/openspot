import OpenspotCore
import SwiftUI

struct AlertHost: NodeHost, @MainActor Equatable {
    let model: SpotsModel
    let id: PanelAlert.ID

    static func == (one: AlertHost, other: AlertHost) -> Bool {
        one.model === other.model && one.id == other.id
    }

    func slot(_ button: String, _ value: String?) {
        model.pressAlert(id, button: button)
    }

    func isSelected(_ node: ViewNode, in tree: ViewTree) -> Bool {
        false
    }
}
