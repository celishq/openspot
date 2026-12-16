import OpenspotCore
import SwiftUI

struct SpotNumberTitle: View {
    let part: SpotPart

    var body: some View {
        if let title = part.title {
            Text(title)
                .font(SpotType.small)
                .modifier(SpotSecondaryText())
                .lineLimit(1)
        }
    }
}
