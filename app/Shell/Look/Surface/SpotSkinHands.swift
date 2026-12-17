import OpenspotCore
import SwiftUI

@MainActor
final class SpotSkinHands {
    static let shared = SpotSkinHands()

    private final class Held {
        weak var hand: SpotSkinHand?

        init(_ hand: SpotSkinHand) {
            self.hand = hand
        }
    }

    private var hands: [String: [Held]] = [:]
    private var over: String?

    func hold(_ hand: SpotSkinHand, of id: String) {
        hands[id, default: []].removeAll { $0.hand == nil || $0.hand === hand }
        hands[id, default: []].append(Held(hand))
    }

    func drop(_ hand: SpotSkinHand, of id: String) {
        hands[id]?.removeAll { $0.hand == nil || $0.hand === hand }
        if hands[id]?.isEmpty == true { hands[id] = nil }
    }

    func move(to point: CGPoint?, in model: SpotsModel) {
        guard SpotSkinCoat.shared.skin != nil || !SpotSkinCoat.shared.spots.isEmpty else { return }
        let placement = point.flatMap { point in model.placements.first { $0.rect.contains(point) } }
        let id = placement.map { model.visible[$0.index].id }
        if let over, over != id { hands[over]?.forEach { $0.hand?.leave() } }
        over = id
        guard let point, let placement, let id else { return }
        let inside = CGPoint(x: point.x - placement.rect.minX, y: point.y - placement.rect.minY)
        hands[id]?.forEach { $0.hand?.enter(inside) }
    }
}
