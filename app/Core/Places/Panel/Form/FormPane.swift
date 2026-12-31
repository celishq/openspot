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
    @ObservationIgnored public let sends = FileSends()
    @ObservationIgnored var pendingAsk: UUID?

    nonisolated deinit {}

    func take(_ draft: FormDraft?, rows: [KeyRow]) {
        let field = draft?.pickedField
        let nextRect = draft.map { draft in field.map { SpotTokens.choiceRect(options: $0.options.count) } ?? SpotTokens.formRect(draft.form, filesHeight: draft.files.height) }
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
