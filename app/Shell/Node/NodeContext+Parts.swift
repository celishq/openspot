import OpenspotCore
import SwiftUI

extension NodeContext {
    var isCard: Bool {
        variants.contains(.card)
    }

    @MainActor func set(_ part: SpotPart, to value: String) {
        if isCard { host.setCardPart(part.id, to: value) } else { host.set(part, to: value) }
    }

    @MainActor func press(_ part: SpotPart) {
        if isCard { host.pressCardPart(part.id) } else { host.press(part) }
    }

    @MainActor func call(of part: SpotPart) -> ScriptCall? {
        isCard ? nil : host.act(of: part)
    }

    @MainActor func keepsIconColumn(_ part: SpotPart) -> Bool {
        panel?.keepsIconColumn(part) == true
    }
}
