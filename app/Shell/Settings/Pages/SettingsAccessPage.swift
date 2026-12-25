import OpenspotCore
import SwiftUI

struct SettingsAccessPage: SettingsPageView {
    let model: SpotsModel
    @Binding var isAboutShown: Bool
    @State private var isFolded = true

    var body: some View {
        let needed = book.access.needed
        let rest = book.access.unneeded
        return Group {
            title(.lead, EmptyView(), SettingsPage.Section.access.title, SettingsPage.Section.access.line, link: PageLink(title: "How Permissions Work…") { isAboutShown = true }) {}
            if !needed.isEmpty {
                group("Privacy & Security") {
                    lines(needed) { access in
                        accessLine(access) { SettingsAccessMark(status: access.status, showsAllowed: false) }
                    }
                }
            }
            if !rest.isEmpty {
                folding("Not Used by Any Spot", rest, isFolded: $isFolded) { accessLine($0) {} }
            }
        }
    }
}
