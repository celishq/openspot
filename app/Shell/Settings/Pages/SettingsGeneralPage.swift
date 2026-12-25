import OpenspotCore
import SwiftUI

struct SettingsGeneralPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        title(of: .general)
        group(nil) { lines(book.rows.rows(in: .general)) { settingLine($0) } }
        hiddenGroup
    }

    @ViewBuilder
    private var hiddenGroup: some View {
        let sources = model.hiddenSources
        if !sources.isEmpty {
            group("Hidden from Search") {
                ForEach(sources) { source in
                    ForEach(source.hidden) { hiddenLine($0, source.name) }
                }
            }
        }
    }
}
