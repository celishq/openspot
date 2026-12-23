import QuartzCore

/// One piece in the air: it shoots out, loses its speed to the air, then sinks as it turns over and sways.
@MainActor
final class Flake {
    static let life = 3.4
    private static let gravity = 1100.0

    let layer = CALayer()
    private let turns: [CGImage]
    private var velocity: CGVector
    private let drag: Double
    private let size = CGFloat.random(in: 0.75...1.25)
    private var angle = Double.random(in: 0..<(2 * .pi))
    private let spin = Double.random(in: -3...3)
    private var turn = Double.random(in: 0..<(2 * .pi))
    private let turnRate = Double.random(in: 4...11)
    private let sway = Double.random(in: 25...70)
    private let swayRate = Double.random(in: 1.6...3.4)
    private let end = Double.random(in: 0.7...1) * Flake.life

    init(turns: [CGImage], scale: CGFloat, at point: CGPoint, aim: Double) {
        self.turns = turns
        let speed = Double.random(in: 500...2000)
        velocity = CGVector(dx: speed * cos(aim), dy: speed * sin(aim))
        drag = Self.gravity / .random(in: 170...330)
        layer.contentsScale = scale
        layer.position = point
        if let face = turns.first { layer.bounds = CGRect(x: 0, y: 0, width: CGFloat(face.width) / scale, height: CGFloat(face.height) / scale) }
    }

    /// Moves it on by `step` seconds, `time` seconds after the burst.
    func move(by step: Double, at time: Double) {
        let kept = exp(-drag * step)
        velocity.dx *= kept
        velocity.dy = velocity.dy * kept - Self.gravity * step * kept
        layer.position.x += (velocity.dx + sway * cos(swayRate * time + angle)) * step
        layer.position.y += velocity.dy * step
        angle += spin * step
        turn = (turn + turnRate * step).truncatingRemainder(dividingBy: 2 * .pi)
        if !turns.isEmpty { layer.contents = turns[Int(turn / (2 * .pi) * Double(turns.count)) % turns.count] }
        layer.transform = CATransform3DScale(CATransform3DMakeRotation(angle, 0, 0, 1), size, size * max(0.12, abs(cos(turn))), 1)
        layer.opacity = Float(min(1, max(0, (end - time) / 0.5)))
    }
}
