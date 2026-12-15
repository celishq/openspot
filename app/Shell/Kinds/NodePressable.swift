import SwiftUI

struct NodePressable<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(\.spotNode.isStill) private var isStill

    var body: some View {
        if isStill {
            label
        } else {
            Button(action: action) { label }
                .buttonStyle(.plain)
        }
    }
}
