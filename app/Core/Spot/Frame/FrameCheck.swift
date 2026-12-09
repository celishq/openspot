import Foundation

public struct FrameCheck: Equatable, Sendable {
    public static let calls = ScriptEntry.all.map(\.name)

    public let output: Frame
    public let partFaults: [String]
    public let lineFaults: [String]

    public init(text: String, kinds: [BlockKind] = BlockKind.all, isApp: Bool = false) {
        FrameParses.meter?.add()
        let lines = SpotLines(text)
        let blocks = Frame.grouping(lines.blocks)
        let output = Frame(lines: lines, grouped: blocks, kinds: kinds)
        let root = FrameRoot(blocks: blocks, kinds: kinds).block
        let placed = Frame.placed(in: output.tree)
        let listed = blocks.filter { block in
            guard let kind = BlockKind.of(block, in: kinds), let id = block.value(kind.word) else { return false }
            return !placed.contains(id) && !kind.presses && block != output.searchField
        }
        let taken = Self.calls.filter { $0 != "drag" || listed.contains { $0.value(ItemKey.file) != nil } }
        var faults: [String] = []
        for block in blocks {
            if let holder = BlockKind.holder(of: block) {
                faults += BlockKind.faults(in: block, kind: holder, kinds: kinds, isApp: isApp)
                continue
            }
            guard let kind = BlockKind.of(block, in: kinds), let id = block.value(kind.word) else { continue }
            if !kinds.contains(where: { $0.word == kind.word }) {
                faults.append("the block \(id) has the kind \(kind.word), which this Openspot doesn't know. It draws its title and detail")
                continue
            }
            if listed.contains(block) {
                faults += BlockKind.unknownKeyFaults(in: block, kinds: kinds, isApp: isApp)
                if taken.contains(id) { faults.append("an item cannot be called \(id)") }
                if kind == .hotkey { faults += kind.faults(block) }
                if let file = block.value(ItemKey.file), !file.hasPrefix("/") {
                    faults.append("the item \(id) names the file \(file), which does not start with /")
                }
                continue
            }
            guard kind.presses, !placed.contains(id) else {
                faults += BlockKind.faults(in: block, kind: kind, kinds: kinds, isApp: isApp)
                continue
            }
            faults += BlockKind.unknownKeyFaults(in: block, kinds: kinds, isApp: isApp)
            if taken.contains(id), id != ScriptEntry.press.name { faults.append("an action cannot be called \(id)") }
            if id != ScriptEntry.press.name, CommandAction(id: id, block: block) == nil { faults += BlockKind.actionFaults(in: block) }
        }
        faults += output.tree.faults
        for id in taken where output.parts.contains(where: { $0.id == id }) {
            faults.append("a part cannot be called \(id)")
        }
        if output.tree.isWritten {
            faults += output.tree.sheetFaults(parts: output.parts)
        }
        var told = Set<String>()
        for field in output.isOut ? [] : root?.fields ?? [] where !RootKey.isKey(field.key, isApp: isApp) && told.insert(field.key).inserted {
            faults.append("the root has an unknown key: \(field.key)")
        }
        if let list = blocks.first(where: BlockKind.items.holds), let hotkeys = list.value(BlockKind.hotkeysKey), hotkeys != "true" {
            faults.append("the list has hotkeys=\(hotkeys), which takes only true")
        }
        if let list = blocks.first(where: BlockKind.items.holds), let peek = list.value(BlockKind.opensPeekKey), peek != "true" {
            faults.append("the list has peek=\(peek), which takes only true")
        }
        self.output = output
        partFaults = faults
        lineFaults = lines.faults.map(\.text)
    }

    public var sheetFaults: [String] {
        (output.parts.isEmpty && output.perLine == nil && output.items.isEmpty ? ["the sheet has no parts"] : []) + output.errors.map { "cannot read the block that starts: \($0)" } + partFaults
    }

    public static func faults(ofSheet text: String) -> [String] {
        var reader = SheetFrames()
        let frames = reader.read(Data(text.utf8)) + [reader.finish()].compactMap(\.self)
        var drawn: String?
        var faults: [String] = []
        for (index, frame) in frames.enumerated() {
            let place = frames.count > 1 ? "frame \(index + 1), " : ""
            let next = FrameStream(frame, after: drawn)
            faults += SpotLines(frame).faults.map { place + $0.text }
            faults += next.changed.map { "\(place)the block \($0.firstLine) gives a known id another kind, so Openspot skips it" }
            drawn = next.drawn
        }
        return faults + FrameCheck(text: drawn ?? frames.last ?? "").sheetFaults
    }
}
