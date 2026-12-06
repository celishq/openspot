import OpenspotCore
import SwiftUI

struct SettingsFormSheet: View {
    let model: SpotsModel
    let session: SpotsModel.FormSession

    var body: some View {
        let draft = session.draft
        VStack(alignment: .leading, spacing: SpotTokens.settingsSheetGap) {
            Text(draft.form.title)
                .font(SpotType.settingsTitle)
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: SpotTokens.formFieldGap) {
                    if let sole = draft.form.soleChoice {
                        picker(sole, in: draft)
                    } else {
                        ForEach(draft.form.fields, id: \.name) { field($0, in: draft) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: SpotTokens.settingsFormHeight)
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: SpotTokens.settingsRowGap) {
                Spacer()
                if draft.isWhole {
                    Button("Done") { model.cancelSettingsForm() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Cancel") { model.cancelSettingsForm() }
                        .keyboardShortcut(.cancelAction)
                    Button("Save") { model.submitSettingsForm() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .controlSize(.large)
            .padding(.top, SpotTokens.settingsSheetTop)
        }
        .padding(SpotTokens.settingsSheetPadding)
        .frame(width: SpotTokens.settingsSheetWidth, alignment: .leading)
    }

    private func picker(_ field: ItemForm.Field, in draft: FormDraft) -> some View {
        let picks = field.picks ?? [draft.values[field.name] ?? ""]
        return VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
            ForEach(field.options, id: \.id) { option in
                Toggle(option.title, isOn: Binding(get: { picks.contains(option.id) }, set: { _ in model.tapSettingsForm(option.id) }))
                    .toggleStyle(.checkbox)
            }
        }
    }

    @ViewBuilder
    private func field(_ field: ItemForm.Field, in draft: FormDraft) -> some View {
        let value = draft.values[field.name] ?? ""
        let set = { (text: String) in model.setSettingsFormValue(text, for: field.name) }
        switch field.type {
        case .choice where field.picks != nil:
            let picks = draft.picks(of: field)
            VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
                ForEach(field.options, id: \.id) { option in
                    Toggle(option.title, isOn: Binding(get: { picks.contains(option.id) }, set: { set(draft.picking(option.id, $0, in: field)) }))
                        .toggleStyle(.checkbox)
                }
            }
        case .choice:
            Picker(field.label, selection: Binding(get: { value }, set: set)) {
                ForEach(field.options, id: \.id) { Text($0.title).tag($0.id) }
            }
        case .switch:
            Toggle(field.label, isOn: Binding(get: { value == "true" }, set: { set($0 ? "true" : "false") }))
        case .secret:
            SecureField(field.label, text: Binding(get: { value }, set: set))
                .textFieldStyle(.roundedBorder)
        case .text, .multiline, .slider:
            TextField(field.label, text: Binding(get: { value }, set: set), prompt: field.placeholder.map { Text($0) }, axis: field.type == .multiline ? .vertical : .horizontal)
                .textFieldStyle(.roundedBorder)
        }
    }
}
