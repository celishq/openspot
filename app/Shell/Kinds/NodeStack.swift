import OpenspotCore
import SwiftUI

struct NodeStack: View {
    let stack: CardStack?
    let style: Style
    let tree: ViewTree
    @Environment(\.spotNode.host) private var host

    var body: some View {
        let pages = stack?.pages ?? []
        let index = min(host.stackPage, max(pages.count - 1, 0))
        NodeBox(children: pages.indices.contains(index) ? [pages[index]] : [], style: style, tree: tree)
    }
}
