@testable import OpenspotCore

extension AttachmentStack {
    mutating func open(over front: FrontApp?, unread: [(source: String, look: AttachmentChip.Look?)]) {
        open(over: front)
        for chip in unread { hold(chip.source, AttachmentHold(app: nil, icon: nil), look: chip.look) }
        place()
    }
}
