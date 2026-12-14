import OpenspotCore
import SwiftUI

struct GroupLink<Label: View>: View {
    let action: () -> Void
    let label: Label

    init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button(action: action) { label }
            .buttonStyle(.link)
            .foregroundStyle(SpotTheme.accent)
            .fixedSize()
    }
}

extension GroupLink where Label == Text {
    init(_ title: String, action: @escaping () -> Void) {
        self.init(action: action) { Text(title) }
    }
}
