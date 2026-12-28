import OpenspotCore
import SwiftUI

struct FloatPeek: View {
    let peek: Peek

    var body: some View {
        if case .blocks(let tree) = peek.look {
            ScrollView {
                NodeTree(tree: tree, pictureTimes: [:])
                    .environment(\.spotNode, NodeContext(variants: Peek.variants))
                    .padding(SpotTokens.padding)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .padding(SpotTokens.padding)
        }
    }
}
