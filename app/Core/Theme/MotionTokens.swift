import Foundation

public enum MotionTokens {
    private static let launchSlow = Double(ProcessInfo.processInfo.environment["OPENSPOT_MOTION_SLOW"] ?? "") ?? 1
    nonisolated(unsafe) public private(set) static var slow = launchSlow
    public static let slowMotion = 10.0
    public static var isSlow: Bool {
        slow != launchSlow
    }

    @discardableResult
    public static func toggleSlowMotion() -> Bool {
        slow = slow == launchSlow ? launchSlow * slowMotion : launchSlow
        return slow != launchSlow
    }

    public static var grow: Double { SpotTokens.layout.motion.grow * slow }
    public static var shrink: Double { SpotTokens.layout.motion.shrink * slow }
    public static var move: Double { SpotTokens.layout.motion.move * slow }
    public static var fadeIn: Double { SpotTokens.layout.motion.fadeIn * slow }
    public static var fadeOut: Double { SpotTokens.layout.motion.fadeOut * slow }
    public static var press: Double { SpotTokens.layout.motion.press * slow }
    public static var dock: Double { 0.3 * slow }
    public static var zoom: Double { dock }
    public static var growBounce: Double { SpotTokens.layout.motion.growBounce }
    public static var moveBounce: Double { SpotTokens.layout.motion.moveBounce }
    public static var pressBounce: Double { SpotTokens.layout.motion.pressBounce }
    public static var shake: Double { 0.25 * slow }
    public static var flash: Double { 0.5 * slow }
    public static var lookHold: Double { 1.2 * slow }
    public static let shakeReach = 6.0
    public static let noteHold: TimeInterval = 2
    public static let refusalWindow: TimeInterval = 0.5
    public static let videoStill: TimeInterval = 0.7
    public static let skinSweep: TimeInterval = 0.9
    public static let skinSweepSteps = 45
    public static let skinSweepSway = 0.25
    public static let keycapArrivalScale = 0.85
    public static let keycapLeastScale = 0.6
    public static let keycapLegendScale = 0.7
    public static let shrinkCurve = (x1: 0.2, y1: 0.1, x2: 0.2, y2: 1.0)
    public static let dockCurve = (x1: 0.2, y1: 0.8, x2: 0.2, y2: 1.0)
    public static let dockBend = 0.05

    public static let visibleTravel = 0.5
    public static var longestTravel: Double { hypot(SpotTokens.layout.windowWidth, SpotTokens.layout.windowHeight) }
    public static var restFraction: Double { visibleTravel / longestTravel }

    public static var growSettle: Double { SpotTokens.layout.motion.settle * slow }
    public static let answerPause = 0.15
    public static let searchPause: TimeInterval = 0.2
    public static var hoverIntent: TimeInterval { 0.12 * slow }
    public static let skinFlowStep = 1.0 / 30
    public static let skinFlowWrap = 3600.0
    public static let skinStickerLeastDelay = 0.02
    public static let skinStickerDelay = 0.1
    public static let skinsTrashGrow = 1.2

    public static let cardShare = 0.5

    public static var shine: Double { 1.6 * slow }
    public static let shineStart = -0.5
    public static let shineEnd = 1.5
    public static let shineHalf = 0.5
    public static var pulse: Double { 0.8 * slow }
    public static let pulseDim = 0.4
    public static let contentStart = 0.2
    public static let contentSoftness = 4.0

    public static let hiddenScale = 1.04
    public static var pressedScale: Double { SpotTokens.layout.motion.pressedScale }
    public static var liftedScale: Double { SpotTokens.layout.motion.liftedScale }
    public static var focusedScale: Double { SpotTokens.layout.motion.focusedScale }
    public static let pushedScale = 0.4
    public static let stepFadeWidth = 0.3
    public static let menuStartScale = 0.9
    public static let hiddenOpacity = 0.001
    public static let edgeScrollSpeed = 500.0
    public static let menuBarSwapScale = 0.5

    public static let cardTurn = 12.0
    public static let cardLean = 9.0
    public static let cardPerspective = 0.6
    public static let cardFollow = 0.18
    public static let cardDrift = 0.05
    public static let cardSwaySpeed = (x: 0.6, y: 0.45)
    public static let cardSwayReach = (x: 0.5, y: 0.35)
    public static let chopFlipPause = 2.0
    public static let chopFlipTolerance = 0.1
    public static let chopMarkScale = 0.4
}
