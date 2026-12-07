import OpenspotCore
import SwiftUI

struct SettingsFormSheet: View {
    let model: SpotsModel
    let session: SpotsModel.FormSession

    var body: some View {
        let draft = session.draft
        VStack(spacing: 0) {
            Form {
                if let sole = draft.form.soleChoice {
                    Section { picker(sole, in: draft) } header: { header(draft) }
                } else {
                    Section { ForEach(draft.form.fields, id: \.name) { field($0, in: draft) } } header: { header(draft) }
                }
            }
            .formStyle(.grouped)
            .frame(height: SpotTokens.settingsFormHeight)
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
            .padding(SpotTokens.settingsSheetPadding)
        }
        .frame(width: SpotTokens.settingsSheetWidth)
    }

    private func header(_ draft: FormDraft) -> some View {
        HStack(spacing: SpotTokens.settingsCompactGap) {
            SettingsSpotIcon(spot: session.entry.spot, side: SpotTokens.settingsRowTile)
            Text(draft.form.title)
                .font(SpotType.settingsGroup)
                .foregroundStyle(.primary)
        }
        .textCase(nil)
    }

    private func picker(_ field: ItemForm.Field, in draft: FormDraft) -> some View {
        let picks = field.picks ?? [draft.values[field.name] ?? ""]
        let color = SpotTheme.settingsSpot(session.entry.id, symbol: session.entry.spot.symbol)
        return ForEach(field.options, id: \.id) { option in
            Toggle(isOn: Binding(get: { picks.contains(option.id) }, set: { _ in model.tapSettingsForm(option.id) })) {
                HStack(spacing: SpotTokens.settingsCompactGap) {
                    if case .symbol(let name) = option.icon {
                        SettingsTile(symbol: name, color: color, side: SpotTokens.settingsRowTile)
                    }
                    Text(option.title)
                        .lineLimit(1)
                }
            }
            .toggleStyle(.switch)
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
            Picker(field.label, selection: Binding(get: { value }, set: { set($0) })) {
                ForEach(field.options, id: \.id) { Text($0.title).tag($0.id) }
            }
        case .switch:
            Toggle(field.label, isOn: Binding(get: { value == "true" }, set: { set($0 ? "true" : "false") }))
        case .secret:
            SecureField(field.label, text: Binding(get: { value }, set: { set($0) }))
                .textFieldStyle(.roundedBorder)
        case .text, .multiline, .slider:
            TextField(field.label, text: Binding(get: { value }, set: { set($0) }), prompt: field.placeholder.map { Text($0) }, axis: field.type == .multiline ? .vertical : .horizontal)
                .textFieldStyle(.roundedBorder)
        }
    }
}
