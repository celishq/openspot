import OpenspotCore
import SwiftUI

extension EnvironmentValues {
    @Entry var spotPictureTimes: [String: Double] = [:]
}

struct NodeView: View {
    let node: ViewNode
    let tree: ViewTree
    @Environment(\.spotNode.isStill) private var isStill

    var body: some View {
        if isStill {
            NodeFace(node: node, tree: tree)
        } else if tree.follows([.selected, .focus], at: node) {
            NodeSelection(node: node, tree: tree)
        } else {
            NodeLive(node: node, tree: tree)
        }
    }
}
