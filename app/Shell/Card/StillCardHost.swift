import OpenspotCore

struct StillCardHost: NodeHost, @MainActor Equatable {
    let stackPage: Int

    func isSelected(_ node: ViewNode, in tree: ViewTree) -> Bool {
        false
    }
}
