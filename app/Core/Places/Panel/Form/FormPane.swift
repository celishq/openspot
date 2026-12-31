import Foundation
import Observation

@MainActor
@Observable
public final class FormPane {
    public private(set) var rect: CGRect?
    public private(set) var hasChoices = false
    public private(set) var isMultiple = false
    public private(set) var pickWord: String?
    public private(set) var hint = HintWords("")
    public internal(set) var saving: String?
    public internal(set) var settings: FormSession?
    public private(set) var shares: [FormFile.ID: Double] = [:]
    @ObservationIgnored var waitsForFiles = false
    @ObservationIgnored private var sends: [FormFile.ID: Task<Void, Never>] = [:]
    @ObservationIgnored var pendingAsk: UUID?

    nonisolated deinit {}

    func send(_ id: FormFile.ID, _ task: Task<Void, Never>) {
        sends[id] = task
    }

    func hear(_ share: Double, of id: FormFile.ID) {
        let whole = (share * 100).rounded(.down) / 100
        guard sends[id] != nil, shares[id] != whole else { return }
        shares[id] = whole
    }

    func endSend(of id: FormFile.ID) {
        sends.removeValue(forKey: id)?.cancel()
        if shares[id] != nil { shares[id] = nil }
    }

    func endSends() {
        waitsForFiles = false
        for id in sends.keys { endSend(of: id) }
    }

    func take(_ draft: FormDraft?, rows: [KeyRow]) {
        let field = draft?.pickedField
        let nextRect = draft.map { draft in field.map { SpotTokens.choiceRect(options: $0.options.count) } ?? SpotTokens.formRect(draft.form, fileRows: draft.fileRows) }
        if nextRect != rect { rect = nextRect }
        let nextHasChoices = draft?.choices != nil
        if nextHasChoices != hasChoices { hasChoices = nextHasChoices }
        let nextPickWord = draft?.isWhole == true ? nil : field?.label
        if nextPickWord != pickWord { pickWord = nextPickWord }
        let nextIsMultiple = draft?.isMultiple == true
        if nextIsMultiple != isMultiple { isMultiple = nextIsMultiple }
        let nextHint = KeyRow.hint(of: rows)
        if nextHint != hint { hint = nextHint }
    }
}
