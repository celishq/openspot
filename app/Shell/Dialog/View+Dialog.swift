import OpenspotCore
import SwiftUI

extension View {
    func dialogFrame(width: CGFloat = SpotTokens.pageSheetWidth) -> some View {
        font(SpotType.body)
            .padding(SpotTokens.dialogInset)
            .frame(width: width, alignment: .leading)
    }
}
