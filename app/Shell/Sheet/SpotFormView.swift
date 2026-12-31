import OpenspotCore
import SwiftUI

struct SpotFormView: View {
    @Environment(\.spotSurfaceEdge) private var surface
    @Environment(\.spotIsShown) private var isShown
    let draft: FormDraft
    let options: any ItemsHost
    let onValue: (String, String) -> Void
    var focused: FormStop?
    var onFocus: (String?) -> Void = { _ in }
    var onSave: () -> Void = {}
    var saving: String?
    let sends: FileSends
    var onChoose: (String) -> Void = { _ in }
    var onResend: (FormFile.ID) -> Void = { _ in }
    var onRemove: (FormFile.ID) -> Void = { _ in }
    @FocusState private var focus: String?

    private var shape: SpotRoundShape {
        SpotRoundShape(surface.inner())
    }

    var body: some View {
        if draft.choices != nil {
            SpotItemsView(host: options)
        } else {
            fields
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: SpotTokens.formFieldGap) {
            ScrollViewReader { scroll in
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: SpotTokens.formFieldGap) {
                        ForEach(draft.form.fields, id: \.name) { field in
                            VStack(alignment: .leading, spacing: SpotTokens.formLabelGap) {
                                Text(field.label)
                                    .font(SpotType.detail)
                                    .modifier(SpotSecondaryText())
                                    .frame(height: SpotTokens.formLabelHeight)
                                control(for: field)
                                    .modifier(StopRing(isFocused: focused == .field(field.name) && field.type != .switch, hasBox: true))
                            }
                            .padding(.vertical, ringRoom)
                            .id(field.name)
                            .padding(.vertical, -ringRoom)
                        }
                    }
                    .padding(ringRoom)
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: SpotTokens.formFieldsHeight(draft.form, filesHeight: draft.files.height) + 2 * ringRoom)
                .padding(-ringRoom)
                .onChange(of: focused) { _, stop in
                    guard let name = stop?.field else { return }
                    scroll.scrollTo(name)
                }
            }
            Button(action: onSave) {
                HStack(spacing: SpotTokens.hintGroupGap) {
                    if saving != nil {
                        Image(systemName: "progress.indicator")
                            .symbolEffect(.variableColor.iterative, isActive: isShown)
                    }
                    Text(saving ?? draft.form.save ?? "Save")
                }
                .font(SpotType.body.weight(.medium))
                .frame(maxWidth: .infinity)
                .frame(height: SpotTokens.listRow)
                .spotFill(isSolid: true, in: shape)
                .contentShape(shape)
            }
            .buttonStyle(.plain)
            .modifier(StopRing(isFocused: focused == .save, hasBox: true))
        }
        .onAppear {
            DispatchQueue.main.async {
                FieldCaret.shared.arm()
                focus = typed(focused?.field ?? draft.form.fields.first?.name)
            }
        }
        .onChange(of: focused) { _, stop in
            let next = typed(stop?.field)
            guard focus != next else { return }
            if next != nil { FieldCaret.shared.arm() }
            focus = next
        }
        .onChange(of: focus) { _, name in
            if name != nil { DispatchQueue.main.async { FieldCaret.shared.makeRoom(in: NSApp.keyWindow) } }
            if name.map(FormStop.field) != focused, name != nil || typed(focused?.field) != nil { onFocus(name) }
        }
    }

    private var ringRoom: CGFloat {
        SpotTokens.focusGap + SpotTokens.ring
    }

    private func typed(_ name: String?) -> String? {
        draft.form.fields.first { $0.name == name && $0.takesFocus }?.name
    }

    private func value(of field: ItemForm.Field) -> Binding<String> {
        Binding(get: { draft.values[field.name] ?? "" }, set: { onValue($0, field.name) })
    }

    @ViewBuilder
    private func control(for field: ItemForm.Field) -> some View {
        switch field.type {
        case .text, .secret:
            ZStack(alignment: .leading) {
                if (draft.values[field.name] ?? "").isEmpty {
                    Text(field.placeholder ?? field.label)
                        .lineLimit(1)
                        .foregroundStyle(SpotTheme.ink.opacity(SpotTheme.secondary))
                        .allowsHitTesting(false)
                }
                Group {
                    if field.type == .secret {
                        SecureField("", text: value(of: field))
                    } else {
                        TextField("", text: value(of: field))
                    }
                }
                .accessibilityLabel(field.label)
                .labelsHidden()
                .textFieldStyle(.plain)
                .focused($focus, equals: field.name)
            }
            .font(SpotType.body)
            .foregroundStyle(SpotTheme.ink)
            .padding(.horizontal, SpotTokens.padding)
            .frame(height: SpotTokens.listRow)
            .background(SpotTheme.ink.opacity(SpotTheme.fill), in: shape)
        case .multiline:
            MacTextArea(source: .value(draft.values[field.name] ?? "") { onValue($0, field.name) }, caretLine: nil)
                .font(SpotType.body)
                .foregroundStyle(SpotTheme.ink)
                .focused($focus, equals: field.name)
                .onKeyPress(.tab) {
                    moveFocus(from: field)
                    return .handled
                }
                .padding(.horizontal, SpotTokens.formInset)
                .padding(.vertical, SpotTokens.formInset)
                .frame(height: SpotTokens.formTextHeight)
                .background(SpotTheme.ink.opacity(SpotTheme.fill), in: shape)
        case .choice:
            Menu {
                ForEach(field.options, id: \.id) { option in
                    if field.picks != nil {
                        Toggle(option.title, isOn: Binding(
                            get: { draft.picked[field.name]?.contains(option.id) == true },
                            set: { onValue(draft.picking(option.id, $0, in: field), field.name) }
                        ))
                    } else {
                        Button(option.title) { onValue(option.id, field.name) }
                    }
                }
            } label: {
                HStack(spacing: 0) {
                    Text(draft.menuTitles[field.name] ?? field.label)
                        .lineLimit(1)
                        .font(SpotType.body)
                        .foregroundStyle(SpotTheme.ink)
                    Spacer(minLength: SpotTokens.padding)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(SpotType.detail)
                        .modifier(SpotSecondaryText())
                }
                .padding(.horizontal, SpotTokens.padding)
                .frame(height: SpotTokens.listRow)
                .background(SpotTheme.ink.opacity(SpotTheme.fill), in: shape)
                .contentShape(shape)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
        case .switch:
            Toggle(field.label, isOn: Binding(get: { draft.values[field.name] == "true" }, set: { onValue($0 ? "true" : "false", field.name) }))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .tint(SpotTheme.accent)
                .modifier(StopRing(isFocused: focused == .field(field.name), hasBox: false))
                .frame(height: SpotTokens.listRow)
        case .slider:
            let range = field.range ?? 0...100
            SpotSlider(level: Double(draft.values[field.name] ?? "") ?? range.lowerBound, range: range, words: draft.values[field.name] ?? "") {
                onValue(String(Int($0.rounded())), field.name)
            }
            .frame(height: SpotTokens.listRow)
        case .file:
            FormFilesView(field: field, value: draft.values[field.name] ?? "", files: draft.files.of(field.name), sends: sends, onChoose: { onChoose(field.name) }, onResend: onResend, onRemove: onRemove)
        }
    }

    private struct StopRing: ViewModifier {
        @Environment(\.spotSurfaceEdge) private var surface
    @Environment(\.spotIsShown) private var isShown
        let isFocused: Bool
        let hasBox: Bool

        func body(content: Content) -> some View {
            let gap = SpotTokens.focusGap
            if hasBox {
                content.overlay(Color.clear.modifier(SpotSelectionRing(isSelected: isFocused, shape: SpotRoundShape(surface.inner(by: SpotTokens.padding - gap)))).padding(-gap))
            } else {
                content.overlay(Color.clear.modifier(SpotSelectionRing(isSelected: isFocused, shape: Capsule())).padding(-gap))
            }
        }
    }

    private func moveFocus(from field: ItemForm.Field) {
        let fields = draft.form.fields
        guard let index = fields.firstIndex(of: field) else { return }
        focus = fields[(index + 1) % fields.count].name
    }
}
