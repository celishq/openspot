import OpenspotCore
import SwiftUI

struct SettingsGeneralPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        title(of: .general)
        let rows = book.rows.rows(in: .general)
        group(nil) { lines(rows.filter { $0.kind != .choice }) { settingLine($0) } }
        group("Time Limits") { lines(rows.filter { $0.kind == .choice }) { settingLine($0) } }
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
