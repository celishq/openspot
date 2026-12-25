import Foundation

struct HubTabState {
    let stop: HubStop
    var folded: Set<HubGroup.Kind> = []
}
