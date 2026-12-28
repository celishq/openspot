import OpenspotCore
import SwiftUI

struct SettingsDefaultChoice: View {
    let row: SettingRow

    var body: some View {
        Text(row.defaultWord).tag("")
        Divider()
    }
}
