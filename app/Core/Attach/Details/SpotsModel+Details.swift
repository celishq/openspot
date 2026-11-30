import Foundation

extension SpotsModel {
    func shownDetails(of query: String, in stack: AttachmentStack? = nil) -> AttachmentDetails? {
        let stack = stack ?? attachments
        guard showsAttachment(of: query, in: stack), let chip = stack.selectedChip, chipMenuTarget(in: stack) == nil, entry(chip.source) != nil else { return nil }
        return chip.details
    }

    func detailsMotion(to shown: AttachmentDetails?, else motion: PanelMotion?) -> PanelMotion? {
        let room = shown?.room ?? 0
        return room == detailsRoom ? motion : .grow(isOpen: room > detailsRoom)
    }

    func takeDetails(_ shown: AttachmentDetails?) {
        if details != shown { details = shown }
    }

    func takeDetails() {
        takeDetails(shownDetails(of: query))
    }

    func showDetails(_ shown: AttachmentDetails?, with rest: () -> Void = {}) {
        guard shown != details else { return rest() }
        change(isShown ? detailsMotion(to: shown, else: .move) : nil) {
            takeDetails(shown)
            rest()
        }
    }
}
