import SwiftUI

struct SpotSkinTry {
    let worn: SpotWornSkin
    let hand: SpotSkinHand
    let isOwn: Bool

    var own: SpotWornSkin?? {
        isOwn ? .some(worn) : nil
    }
}
