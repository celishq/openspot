import Foundation

extension SpotsModel {
    public func searchHub(_ text: String) {
        asOnePress {
            guard hub.search(text, settings: settingsBook.index) else { return }
            guard hub.search.isSearching else { return hub.session.follow.cancel() }
            hub.session.follow.after(.seconds(MotionTokens.searchPause)) { [weak self] in self?.followSearch() }
        }
    }

    public func showAll(in group: HubGroup.Kind) {
        asOnePress {
            _ = hub.showAll(in: group)
        }
    }

    func followSearch() {
        asOnePress {
            hub.session.follow.cancel()
            hub.followSearch()
        }
    }

    public func findInHub() {
        asOnePress {
            hub.search.focusField()
        }
    }

    public func takeSearchKey(_ key: ActionKey, editing: HubEditing) -> HubSearchTurn? {
        guard isHubOpen, menu == nil, !hasStoreAsk, gesture == nil, carry == nil, let turn = hub.search.turn(of: key, editing: editing, isFieldShown: hub.pane.isListShown) else { return nil }
        asOnePress {
            switch turn {
            case .focus: hub.search.focusField()
            case .clear: searchHub("")
            case .close: closeHub()
            case .follow: followSearch()
            }
        }
        return turn
    }
}
