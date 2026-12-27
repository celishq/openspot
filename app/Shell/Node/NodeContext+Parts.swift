import OpenspotCore
import SwiftUI

extension NodeContext {
    var isCard: Bool {
        variants.contains(.card)
    }

    @MainActor func call(of part: SpotPart) -> ScriptCall? {
        isCard ? nil : host.act(of: part)
    }

    @MainActor func keepsIconColumn(_ part: SpotPart) -> Bool {
        panel?.keepsIconColumn(part) == true
    }
}
