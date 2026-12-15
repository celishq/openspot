import OpenspotCore
import SwiftUI

struct SpotNumberDetail: View {
    let part: SpotPart

    var body: some View {
        if let detail = part.detail {
            SpotToneWords(text: detail, tone: part.tone)
        }
    }
}
