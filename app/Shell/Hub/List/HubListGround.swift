import AppKit
import SwiftUI

struct HubListGround: NSViewRepresentable {
    func makeNSView(context: Context) -> HubListGroundView {
        HubListGroundView()
    }

    func updateNSView(_ ground: HubListGroundView, context: Context) {}
}
