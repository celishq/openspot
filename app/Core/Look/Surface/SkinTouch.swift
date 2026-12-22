import CoreGraphics
import Foundation

public final class SkinTouch {
    public private(set) var field: TouchField
    public private(set) var at = CGPoint(x: -999, y: -999)
    public private(set) var nearness = 0.0
    public private(set) var press = 0.0
    public private(set) var tilt = CGVector.zero
    private var material = Skin.Material.flat
    private var strength = 0.9
    private var airy = 0.0
    private var target = CGPoint(x: -999, y: -999)
    private var isInside = false
    private var isPressed = false
    private var wasPressed = false
    private var sunk = 0.0
    private var spare = 0.0
    private var nearnessPace = 0.0
    private var pressPace = 0.0
    private var tiltPace = CGVector.zero
    private static let step = 1 / 240.0
    private static let longest = 1 / 30.0

    public init(size: CGSize) {
        field = TouchField(size: size)
    }

    public func take(material: Skin.Material, strength: Double, airy: Double) {
        if material != self.material { field = TouchField(size: field.size) }
        (self.material, self.strength, self.airy) = (material, strength, airy)
    }

    public func fit(_ size: CGSize) {
        if size != field.size { field = TouchField(size: size) }
    }

    public func enter(_ point: CGPoint) {
        if !isInside { at = point }
        target = point
        isInside = true
    }

    public func leave() {
        isInside = false
        isPressed = false
    }

    public func press(_ isOn: Bool) {
        isPressed = isOn
    }

    public var isResting: Bool {
        (material == .flat || material == .hard || field.peak == 0) && !isPressed && abs(press) < 0.005 && abs(pressPace) < 0.02
            && abs(nearness - (isInside ? 1 : 0)) < 0.005 && abs(nearnessPace) < 0.02 && hypot(tilt.dx, tilt.dy) < 0.002
            && hypot(tiltPace.dx, tiltPace.dy) < 0.01 && (!isInside || hypot(target.x - at.x, target.y - at.y) < 0.2)
    }

    public func rest() {
        spare = 0
    }

    public func advance(_ time: Double) {
        spare += min(time, Self.longest)
        while spare >= Self.step {
            spare -= Self.step
            take(Self.step)
        }
    }

    private func take(_ time: Double) {
        let old = at
        let share = 1 - exp(-time * 55)
        if isInside { at = CGPoint(x: at.x + (target.x - at.x) * share, y: at.y + (target.y - at.y) * share) }
        nearnessPace += (((isInside ? 1 : 0) - nearness) * 150 - nearnessPace * 25) * time
        nearness += nearnessPace * time
        pressPace += (((isPressed ? 1 : 0) - press) * 320 - pressPace * 36) * time
        press += pressPace * time
        let aim = isPressed ? CGVector(dx: (at.x / field.size.width - 0.5) * 0.7, dy: (at.y / field.size.height - 0.5) * 0.7) : .zero
        tiltPace.dx += ((aim.dx - tilt.dx) * 260 - tiltPace.dx * 33) * time
        tiltPace.dy += ((aim.dy - tilt.dy) * 260 - tiltPace.dy * 33) * time
        tilt.dx += tiltPace.dx * time
        tilt.dy += tiltPace.dy * time
        let strong = Float(strength), step = Float(time)
        switch material {
        case .liquid:
            if isInside { field.strokeWater(from: old, to: at, strength: strong) }
            if isPressed, !wasPressed { field.dropWater(at: at, strength: strong) }
            field.stepWater(step)
        case .soft:
            let loose = Float(airy), limit = (0.6 + 6.4 * strong) * (1 + 0.35 * loose)
            sunk(by: hypot(at.x - old.x, at.y - old.y), in: time)
            if isInside {
                field.strokeHair(from: old, to: at, time: step, strength: strong, sunk: Float(sunk), limit: limit, airy: loose)
                if isPressed { field.pressHair(at: at, time: step, strength: strong, airy: loose) }
            }
            field.stepHair(step, airy: loose, limit: limit)
        case .flat, .hard:
            break
        }
        wasPressed = isPressed
    }

    private func sunk(by travel: Double, in time: Double) {
        sunk += (1 - sunk) * (1 - exp(-travel / 26))
        sunk *= exp(-time * 2.2 * (1 - min(travel / time / 120, 1)))
    }
}
