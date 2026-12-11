import OpenspotCore
import QuartzCore
import SwiftUI

extension EnvironmentValues {
    @Entry var spotIsShown = true
    @Entry var spotPanel = OpenspotCore.PanelLayout()
    @Entry var spotFade = 1.0
    #if OPENSPOT_TOOLS
    @Entry var spotDrawsGlass = SpotMotionProbe.drawsGlass
    #else
    @Entry var spotDrawsGlass = true
    #endif
    @Entry var spotIsHeld = false
    @Entry var spotMoves = true
}

enum SpotMotion {
    static func grow(isOpen: Bool) -> Animation {
        grow(isOpen: isOpen, duration: isOpen ? MotionTokens.grow : MotionTokens.shrink)
    }

    static func grow(isOpen: Bool, duration: Double) -> Animation {
        isOpen ? spring(duration: duration, bounce: MotionTokens.growBounce) : .timingCurve(MotionTokens.shrinkCurve.x1, MotionTokens.shrinkCurve.y1, MotionTokens.shrinkCurve.x2, MotionTokens.shrinkCurve.y2, duration: duration)
    }

    static var zoom: Animation { grow(isOpen: true, duration: MotionTokens.zoom) }

    static var dock: Animation {
        .timingCurve(MotionTokens.dockCurve.x1, MotionTokens.dockCurve.y1, MotionTokens.dockCurve.x2, MotionTokens.dockCurve.y2, duration: MotionTokens.dock)
    }

    static func dock(through poses: [CATransform3D], duration: Double) -> CAKeyframeAnimation {
        let curve = MotionTokens.dockCurve
        let animation = CAKeyframeAnimation(keyPath: "transform")
        animation.values = poses
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(controlPoints: Float(curve.x1), Float(curve.y1), Float(curve.x2), Float(curve.y2))
        return animation
    }

    static var move: Animation { spring(duration: MotionTokens.move, bounce: MotionTokens.moveBounce) }

    static func fade(isShown: Bool) -> Animation {
        .easeOut(duration: isShown ? MotionTokens.fadeIn : MotionTokens.fadeOut)
    }

    static func fade(_ window: NSWindow, isShown: Bool, then done: @escaping @MainActor () -> Void) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = isShown ? MotionTokens.fadeIn : MotionTokens.fadeOut
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = isShown ? 1 : 0
        }, completionHandler: { MainActor.assumeIsolated { done() } })
    }

    static var shake: some Keyframes<CGFloat> {
        let reach = MotionTokens.shakeReach
        let step = MotionTokens.shake / 5
        return KeyframeTrack {
            CubicKeyframe(reach, duration: step)
            CubicKeyframe(-reach * 0.8, duration: step)
            CubicKeyframe(reach * 0.5, duration: step)
            CubicKeyframe(-reach * 0.25, duration: step)
            CubicKeyframe(0, duration: step)
        }
    }

    static var flash: some Keyframes<Double> {
        KeyframeTrack {
            LinearKeyframe(1, duration: 0)
            CubicKeyframe(0, duration: MotionTokens.flash)
        }
    }

    static var press: Animation { spring(duration: MotionTokens.press, bounce: MotionTokens.pressBounce) }

    private static func spring(duration: Double, bounce: Double) -> Animation {
        Animation(SpotSpring(duration: duration, bounce: bounce))
    }

    static let shine = Animation.linear(duration: MotionTokens.shine).repeatForever(autoreverses: false)
    static let pulse = Animation.easeInOut(duration: MotionTokens.pulse).repeatForever(autoreverses: true)

    static func animation(_ motion: PanelMotion) -> Animation {
        switch motion {
        case .grow(let isOpen): grow(isOpen: isOpen)
        case .dock: dock
        case .move: move
        case .fade: fade(isShown: true)
        }
    }
}
