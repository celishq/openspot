import OpenspotCore
import SwiftUI

struct HubFilled<Content: View>: View {
    let model: SpotsModel
    let content: Content

    var body: some View {
        if model.hub.isFilled {
            content
        } else {
            Color.clear
        }
    }
}
