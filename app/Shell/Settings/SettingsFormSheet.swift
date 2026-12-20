import OpenspotCore
import SwiftUI

struct SettingsFormSheet: View {
    let model: SpotsModel
    let session: SpotsModel.FormSession

    var body: some View {
        let draft = session.draft
        VStack(spacing: 0) {
            DialogHead(title: draft.form.title, line: nil) { SpotIcon(spot: session.entry.spot, side: SpotTokens.dialogTile) }
                .padding([.horizontal, .top], SpotTokens.dialogInset)
            if draft.form.isStacked {
                VStack(alignment: .leading, spacing: SpotTokens.dialogInset) {
                    ForEach(draft.form.fields, id: \.name) { stacked($0, in: draft) }
                }
                .padding(SpotTokens.dialogInset)
            } else {
                Form {
                    if let sole = draft.form.soleChoice {
                        Section { picker(sole, in: draft) }
                    } else {
                        Section { ForEach(draft.form.fields, id: \.name) { field($0, in: draft) } }
                    }
                }
                .formStyle(.grouped)
                .frame(height: SpotTokens.pageFormHeight)
            }
            DialogFoot {
                if draft.isWhole {
                    Button("Done") { model.cancelSettingsForm() }
                        .buttonStyle(.dialogMain)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button(draft.escapeWords) { model.cancelSettingsForm() }
                        .keyboardShortcut(.cancelAction)
                    Button(draft.form.save ?? "Save") { model.submitSettingsForm() }
                        .buttonStyle(.dialogMain)
                        .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .padding([.horizontal, .bottom], SpotTokens.dialogInset)
        }
        .frame(width: SpotTokens.pageSheetWidth)
    }

    private func stacked(_ field: ItemForm.Field, in draft: FormDraft) -> some View {
        let value = draft.values[field.name] ?? ""
        return VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
            Text(field.label)
                .font(SpotType.pageLine)
                .foregroundStyle(.secondary)
            if field.isReadOnly {
                Text(value)
                    .font(SpotType.code)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(SpotTokens.pageNotePadding)
                    .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.pageRecordCorner))
            } else {
                self.field(field, in: draft)
                    .labelsHidden()
                    .onSubmit { model.submitSettingsForm() }
            }
        }
    }

    private func picker(_ field: ItemForm.Field, in draft: FormDraft) -> some View {
        let picks = field.picks ?? [draft.values[field.name] ?? ""]
        let color = SpotTheme.settingsSpot(session.entry.id, symbol: session.entry.spot.symbol)
        return ForEach(field.options, id: \.id) { option in
            Toggle(isOn: Binding(get: { picks.contains(option.id) }, set: { _ in model.tapSettingsForm(option.id) })) {
                HStack(spacing: SpotTokens.pageCompactGap) {
                    if case .symbol(let name) = option.icon {
                        IconTile(symbol: name, color: color, side: SpotTokens.pageRowTile)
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
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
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
