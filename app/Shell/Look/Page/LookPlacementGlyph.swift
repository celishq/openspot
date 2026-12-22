import OpenspotCore
import SwiftUI

struct LookPlacementGlyph: View {
    let lay: Skin.Lay

    private static let gap = SpotTokens.pageLookPlacementGap
    private static let cell = (1 - gap) / 2
    private static let field = cell * SpotTokens.pageLookPlacementField
    private static let ratio = 1 / (field + gap * 2 + cell * 2)

    var body: some View {
        Canvas { context, size in
            let rects = Self.rects(width: size.width)
            let corner = Self.cell * size.width * SpotTokens.pageLookPlacementCorner
            let shapes = rects.map { Path(roundedRect: $0, cornerRadius: corner, style: .continuous) }
            for shape in shapes {
                context.fill(shape, with: .color(Color.primary.opacity(SpotTheme.settingsStepFill)))
            }
            for place in Self.places(of: lay, in: size, rects: rects, shapes: shapes) {
                var art = context
                art.clip(to: place.clip)
                for part in Self.motif(in: place.square) {
                    art.fill(part.path, with: .color(Color.accentColor.opacity(part.strength)))
                }
            }
        }
        .aspectRatio(Self.ratio, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private static func rects(width: CGFloat) -> [CGRect] {
        let gap = gap * width, cell = cell * width, field = field * width
        var rects = [CGRect(x: 0, y: 0, width: width, height: field)]
        let columns = SpotTokens.pageLookPlacementColumns
        for index in 0..<(columns * columns) {
            let column = CGFloat(index % columns), row = CGFloat(index / columns)
            rects.append(CGRect(x: column * (cell + gap), y: field + gap + row * (cell + gap), width: cell, height: cell))
        }
        return rects
    }

    private static func places(of lay: Skin.Lay, in size: CGSize, rects: [CGRect], shapes: [Path]) -> [(clip: Path, square: CGRect)] {
        let middle = SpotTokens.pageLookPlacementMiddle
        switch lay {
        case .panel:
            return [(shapes.reduce(into: Path()) { $0.addPath($1) }, cover(CGRect(origin: .zero, size: size), scale: 1, crop: middle))]
        case .cards:
            return rects.indices.map { (shapes[$0], cover(rects[$0], scale: 1, crop: middle)) }
        case .pieces:
            let crops = SpotTokens.pageLookPlacementCrops
            return rects.indices.map { (shapes[$0], cover(rects[$0], scale: SpotTokens.pageLookPlacementZoom, crop: crops[$0 % crops.count])) }
        }
    }

    private static func cover(_ rect: CGRect, scale: CGFloat, crop: CGPoint) -> CGRect {
        let side = max(rect.width, rect.height) * scale
        return CGRect(x: rect.minX - crop.x * (side - rect.width), y: rect.minY - crop.y * (side - rect.height), width: side, height: side)
    }

    private static func motif(in square: CGRect) -> [(path: Path, strength: Double)] {
        let point = { (unit: CGPoint) in CGPoint(x: square.minX + unit.x * square.width, y: square.minY + unit.y * square.height) }
        let circles = SpotTokens.pageLookMotifCircles.map { unit in
            Path(ellipseIn: CGRect(origin: point(unit.origin), size: CGSize(width: unit.width * square.width, height: unit.height * square.height)))
        }
        let wave = SpotTokens.pageLookMotifWave
        var line = Path()
        line.move(to: point(wave[0]))
        line.addCurve(to: point(wave[3]), control1: point(wave[1]), control2: point(wave[2]))
        let band = line.strokedPath(StrokeStyle(lineWidth: square.width * SpotTokens.pageLookMotifWaveWidth, lineCap: .round))
        return [(Path(square), SpotTheme.settingsTarget), (band, SpotTheme.settingsLookWall)] + circles.map { ($0, 1) }
    }
}
