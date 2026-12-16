import OpenspotCore
import SwiftUI

struct SpotFileFault: View {
    let name: String
    let reason: String

    var body: some View {
        ContentUnavailableView("Openspot Can't Open “\(name)”", systemImage: "exclamationmark.triangle", description: Text(reason))
    }
}
