import OpenspotCore
import SwiftUI

struct HubSectionTitle: View {
    let group: HubGroup
    let model: SpotsModel

    var body: some View {
        GroupHead(group.title) {
            if let note = group.kind.note {
                SettingsInfo(text: note)
            }
            if let count = group.count {
                Text("\(count)")
                    .monospacedDigit()
            }
        } link: {
            if group.updatesAll {
                GroupLink("Update All") { model.updateAll() }
            }
        }
    }
}
