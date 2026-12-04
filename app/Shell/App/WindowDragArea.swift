import SwiftUI

struct WindowDragArea: View {
    let isOn: Bool

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .modifier(WindowDragGrip(isOn: isOn))
    }
}
