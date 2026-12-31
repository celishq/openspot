import Foundation

extension SpotsModel {
    var formRows: [KeyRow] {
        guard let form else { return [] }
        let draft = form.draft
        let act = draft.returnAct
        let change = { [self] (work: @escaping (inout FormDraft) -> Bool) -> @MainActor (ActionKey) -> Bool? in
            { [self] _ in
                guard var next = self.form?.draft, work(&next) else { return nil }
                if next != self.form?.draft { self.form?.draft = next }
                return true
            }
        }
        return [
            KeyRow("return", words: act?.words) { [self] _ in
                guard let act, var next = self.form?.draft else { return nil }
                if act == .choose, let field = next.focusedField, field.type == .file {
                    chooseFormFiles(for: field.name)
                    return true
                }
                if next.press(act) { submitForm() } else if next != self.form?.draft { self.form?.draft = next }
                return true
            },
            KeyRow("return", command: true, words: act == .save || draft.choices != nil ? nil : FormAct.save.words, does: { [self] _ in submitForm() }),
            KeyRow("a", command: true, shift: true, words: draft.isMultiple ? (draft.picksAll ? "Deselect all" : "Select all") : nil) { [self] _ in
                guard draft.isMultiple else { return nil }
                if let all = form.draft.togglingAll() { send(form, all) }
                return true
            },
            KeyRow("up", act: change { $0.step(by: -1) }),
            KeyRow("down", act: change { $0.step(by: 1) }),
            KeyRow("up", command: true, act: change { $0.jump(by: -1) }),
            KeyRow("down", command: true, act: change { $0.jump(by: 1) }),
            KeyRow("left", act: change { $0.turn(by: -1) }),
            KeyRow("right", act: change { $0.turn(by: 1) }),
            KeyRow("backspace") { [self] _ in
                guard let field = self.form?.draft.focusedField, field.type == .file, let last = self.form?.draft.files.of(field.name).last else { return nil }
                removeFormFile(last.id)
                return true
            },
            KeyRow("escape", words: draft.escapeWords) { [self] _ in
                guard var next = self.form?.draft else { return nil }
                if next.escape() { cancelForm() } else if next != self.form?.draft { self.form?.draft = next }
                return true
            },
        ]
    }
}
