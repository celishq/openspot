import SwiftUI

/// The bar of a sheet that is a window: its red button deletes the sheet, and the other two are off, as in a window
/// of the Mac that neither folds nor fills the screen.
struct TitleBar<Name: View>: View {
    let onClose: () -> Void
    @ViewBuilder let name: Name
    @State private var hovers = false

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Color(red: 1, green: 0.37, blue: 0.34))
                .overlay { Image(systemName: "xmark").font(.system(size: 7, weight: .heavy)).foregroundStyle(.black.opacity(0.55)).opacity(hovers ? 1 : 0) }
                .frame(width: 12, height: 12)
            ForEach(0..<2, id: \.self) { _ in Circle().fill(.primary.opacity(0.16)).frame(width: 12, height: 12) }
            name.padding(.leading, 6)
        }
        .frame(height: Style.titleBar)
        .overlay(alignment: .leading) {
            Button(action: onClose) { Color.clear.frame(width: 26, height: 26).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .onHover { hovers = $0 }
                .help("Delete sheet")
                .accessibilityLabel("Delete sheet")
                .padding(.leading, -7)
        }
    }
}
