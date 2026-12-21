import OpenspotCore
import SwiftUI

struct NodeStack: View {
    let node: ViewNode
    let style: Style
    let tree: ViewTree
    @Environment(\.spotNode.host) private var host

    var body: some View {
        NodeBox(children: tree.children(of: node, page: host.stackPage), style: style, tree: tree)
    }
}
