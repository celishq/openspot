import CoreGraphics
import Foundation

extension SpotsModel {
    public func pick(_ id: String) {
        choose([id])
    }

    public func fold(_ group: HubGroup.Kind) {
        asOnePress {
            hub.fold(group)
        }
    }

    public func show(grouping: HubGrouping) {
        asOnePress {
            hub.show(grouping)
        }
    }

    public func setOnPanel(_ isOn: Bool, of ids: [String]? = nil) {
        asOnePress {
            let items = ids.map { ids in ids.compactMap { id in hub.items.first { $0.id == id } } } ?? hub.chosenItems
            for item in items {
                if isOn, item.place == .offPanel { addToPanel(item.id) } else if !isOn, item.place == .onPanel { takeOffPanel(item.id) }
            }
        }
    }

    public func hubRow(atWindow point: CGPoint) -> String? {
        hub.row(atWindow: point)
    }

    public func togglePick(_ id: String) {
        asOnePress {
            hub.session.hasListFocus = true
            hub.toggle(id)
        }
    }

    public func extendPick(to id: String) {
        asOnePress {
            hub.session.hasListFocus = true
            hub.extend(to: id)
        }
    }

    public func listSelected(_ ids: Set<String>, isKey: Bool = false) {
        asOnePress {
            hub.session.hasListFocus = true
            if ids != hub.selection.chosen { choose(ids, isKey: isKey) }
        }
    }

    public func choose(_ ids: Set<String>, isKey: Bool = false) {
        asOnePress {
            revealingPane {
                hub.session.hasListFocus = true
                hub.choose(ids, isKey: isKey)
            }
        }
    }
}
