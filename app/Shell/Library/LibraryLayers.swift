import OpenspotCore
import SwiftUI

struct LibraryLayers: View {
    let model: SpotsModel

    var body: some View {
        ZStack(alignment: .topLeading) {
            if model.isMenuOpen {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { model.leaveMenu() }
            }
            GeometryReader { box in
                SpotArrangePages(model: model, size: box.size)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
    }
}
