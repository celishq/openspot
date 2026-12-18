import SwiftUI

struct HubRowNote: ViewModifier {
    let note: String?

    func body(content: Content) -> some View {
        if let note {
            content.help(note)
        } else {
            content
        }
    }
}
