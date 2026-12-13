import OpenspotCore
import SwiftUI

struct GroupHead: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(SpotType.hubHead)
            .foregroundStyle(.secondary)
            .textCase(nil)
    }
}
