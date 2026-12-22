import Observation
import OpenspotCore
import SwiftUI

@MainActor @Observable
final class SpotSkinHand {
    private(set) var isLive = false
    private(set) var pose = SpotSkinPose()
    @ObservationIgnored let touch: SkinTouch
    @ObservationIgnored private var last: Date?
    @ObservationIgnored private var stamp = 0

    init(size: CGSize) {
        touch = SkinTouch(size: size)
    }

    func enter(_ point: CGPoint) {
        touch.enter(point)
        wake()
    }

    func leave() {
        touch.leave()
        wake()
    }

    func press(_ isOn: Bool) {
        touch.press(isOn)
        wake()
    }

    func tick(_ date: Date, skin: Skin) {
        guard isLive else { return }
        touch.take(material: skin.material, strength: skin.touchStrength, airy: skin.airiness)
        touch.advance(last.map { date.timeIntervalSince($0) } ?? 0)
        last = date
        stamp += 1
        pose = SpotSkinPose(touch, stamp: stamp)
        guard touch.isResting else { return }
        touch.rest()
        last = nil
        isLive = false
    }

    private func wake() {
        if !isLive { isLive = true }
    }
}
