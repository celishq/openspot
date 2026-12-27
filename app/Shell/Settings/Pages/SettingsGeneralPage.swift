import OpenspotCore
import SwiftUI

struct SettingsGeneralPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        ForEach(book.rows.groups(in: .general)) { part in
            group(part.title) { lines(part.rows) { settingLine($0) } }
        }
        hiddenGroup
    }

    @ViewBuilder
    private var hiddenGroup: some View {
        let sources = model.searchPane.hiddenSources
        if !sources.isEmpty {
            group(SpotSettings.Part.hidden.title) {
                ForEach(sources) { source in
                    ForEach(source.hidden) { hiddenLine($0, source.name) }
                }
            }
        }
    }
}
