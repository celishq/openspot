import OpenspotCore

struct StillHost: NodeHost, @MainActor Equatable {
    var stackPage = 0

    func isSelected(_ node: ViewNode, in tree: ViewTree) -> Bool {
        false
    }
}
