import OpenspotCore
import SwiftUI

extension PageView {
    @ViewBuilder
    func canDoGroup(_ page: SpotPage) -> some View {
        if let canDo = page.canDo {
            group("What It Can Do") {
                ForEach(SpotCanDo.Row.allCases, id: \.self) { row in
                    CanDoRow(row: row, facts: canDo.facts(in: row))
                }
            }
        }
    }
}
