import OpenspotCore
import SwiftUI

struct HubAccountIcon: View {
    let model: SpotsModel
    let side: CGFloat

    var body: some View {
        let book = model.settingsBook
        SettingsAvatar(side: side, key: book.account?.signedIn == true ? book.account?.id : nil, chop: book.author?.chop ?? .plain)
            .id(book.signEdition)
    }
}
