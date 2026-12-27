import OpenspotCore
import SwiftUI

struct SpotAttachmentCover: ViewModifier {
    let model: SpotsModel

    func body(content: Content) -> some View {
        content.spotShown(!model.attachments.coversField)
    }
}
