import Foundation

public struct ListForm: Equatable, Sendable {
    public let row: SettingRow
    public internal(set) var draft: FormDraft

    var item: String {
        draft.form.fields.map { (draft.values[$0.name] ?? "").trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
    }
}
