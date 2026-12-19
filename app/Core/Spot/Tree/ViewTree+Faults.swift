import CoreGraphics
import Foundation

extension ViewTree {
    private static let letterWidth: CGFloat = 6.5
    private static let detailLetterWidth: CGFloat = 5.5
    private static let controlWidth: CGFloat = 52
    private static let smallSwatchWidth: CGFloat = 18

    func sheetFaults(parts: [SpotPart]) -> [String] {
        let accents = parts.filter { part in part.isPressable && nodes[part.id]?.style.resolved(for: [.sheet]).fill == .accent }
        var faults = accents.count > 1 ? ["only one button can use bg-accent"] : []
        var words = Dictionary(parts.compactMap { part in Self.wordsWidth(of: part, isText: nodes[part.id].map { BlockKind.wordsKinds.contains($0.kind) } ?? false).map { (part.id, $0) } }) { first, _ in first }
        for node in nodes.values where node.isMark { words[node.id] = node.style.resolved(for: [.sheet]).width?.points(of: 0) ?? SpotTokens.listIconSize }
        let frames = frames(in: SpotTokens.partsWidth, room: SpotTokens.partsMaxHeight, known: KnownSizes(words: words))
        for id in shown(in: [.sheet]) {
            guard let node = nodes[id], let frame = frames[id] else { continue }
            let style = node.style.resolved(for: [.sheet])
            if BlockKind.wordsKinds.contains(node.kind), frame.height < leafHeight(node, style, width: frame.width) - 0.5 {
                faults.append("the text \(id) is \(Int(frame.height))pt tall, so its words are cut. Give it more room")
            }
            guard node.source == nil, let part = parts.first(where: { $0.id == id }), let width = words[id], !part.fillsHeight,
                  !BlockKind.wordsKinds.contains(node.kind) else { continue }
            if width > frame.width + 0.5 { faults.append("the title of the part \(id) may not fit its cell") }
        }
        return faults
    }

    private static func wordsWidth(of part: SpotPart, isText: Bool) -> CGFloat? {
        guard let title = part.title else { return nil }
        if isText { return max(CGFloat(title.count) * letterWidth, CGFloat(part.detail?.count ?? 0) * detailLetterWidth) }
        var control = part.control == .none && part.press != .line ? 0 : controlWidth
        if case .swatches = part.control { control = smallSwatchWidth }
        let detail = part.detail.map { CGFloat($0.count) * detailLetterWidth + 2 * SpotTokens.partGap } ?? 0
        return CGFloat(title.count) * letterWidth + detail + (part.press == .line ? 0 : control)
    }
}
