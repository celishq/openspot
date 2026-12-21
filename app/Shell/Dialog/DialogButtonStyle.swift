import OpenspotCore
import SwiftUI

struct DialogButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) { configuration.label }
            .buttonStyle(.borderedProminent)
            .tint(configuration.role == .destructive ? SpotTheme.dialogDestructive : nil)
    }
}

extension PrimitiveButtonStyle where Self == DialogButtonStyle {
    static var dialogMain: DialogButtonStyle { DialogButtonStyle() }
}
