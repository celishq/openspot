import OpenspotCore
import SwiftUI

struct DialogButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) { configuration.label }
            .buttonStyle(.borderedProminent)
            .tint(configuration.role == .destructive ? SpotTheme.dialogDestructive : nil)
    }
}

extension View {
    func dialogMain(key: KeyboardShortcut? = .defaultAction) -> some View {
        buttonStyle(DialogButtonStyle()).keyboardShortcut(key)
    }
}
