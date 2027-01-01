import OpenspotCore
import SwiftUI

struct FloatMenuPlace: View {
    let model: SpotsModel
    let id: String
    let item: SpotMenuAnchor.Item?
    let onMenu: (CGRect?) -> Void

    var body: some View {
        let isOpen = model.menu != nil && model.menuHome == .float(id)
        GeometryReader { proxy in
            let window = proxy.frame(in: .global)
            let row = item.map { proxy[$0.bounds].offsetBy(dx: window.minX, dy: window.minY) } ?? CGRect(x: window.minX, y: window.minY, width: window.width, height: 0)
            Color.clear.onChange(of: isOpen ? row : nil) { _, place in onMenu(place) }
        }
        .allowsHitTesting(false)
    }
}
