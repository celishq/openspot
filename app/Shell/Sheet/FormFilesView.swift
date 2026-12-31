import OpenspotCore
import SwiftUI

struct FormFilesView: View {
    let field: ItemForm.Field
    let value: String
    let files: [FormFile]
    let pane: FormPane
    let onChoose: () -> Void
    let onResend: (FormFile.ID) -> Void
    let onRemove: (FormFile.ID) -> Void
    @Environment(\.spotSurfaceEdge) private var surface

    private var shape: SpotRoundShape {
        SpotRoundShape(surface.inner())
    }

    private var words: String {
        if !files.isEmpty { return field.isMany ? "Add more files…" : "Choose another file…" }
        if !value.isEmpty { return URL(fileURLWithPath: value).lastPathComponent }
        return field.placeholder ?? (field.isMany ? "Choose files…" : "Choose a file…")
    }

    var body: some View {
        VStack(spacing: SpotTokens.formLabelGap) {
            ForEach(files) { file in
                row(of: file)
            }
            Button(action: onChoose) {
                HStack(spacing: SpotTokens.hintGroupGap) {
                    Image(systemName: "paperclip")
                    Text(words)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .font(SpotType.body)
                .foregroundStyle(SpotTheme.ink)
                .padding(.horizontal, SpotTokens.padding)
                .frame(height: SpotTokens.listRow)
                .background(SpotTheme.ink.opacity(SpotTheme.fill), in: shape)
                .contentShape(shape)
            }
            .buttonStyle(.plain)
            .disabled(field.isReadOnly)
            .accessibilityLabel("\(field.label): \(words)")
        }
    }

    private func row(of file: FormFile) -> some View {
        HStack(spacing: SpotTokens.hintGroupGap) {
            VStack(alignment: .leading, spacing: 0) {
                Text(file.name)
                    .font(SpotType.body)
                    .foregroundStyle(SpotTheme.ink)
                    .truncationMode(.middle)
                Group {
                    if let failure = file.failure {
                        Text(failure)
                            .foregroundStyle(SpotTheme.bad)
                            .help(failure)
                    } else {
                        FormFileSize(file: file, pane: pane)
                            .modifier(SpotSecondaryText())
                    }
                }
                .font(SpotType.detail)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if file.failure != nil {
                mark("arrow.clockwise", label: "Try again to send \(file.name)") { onResend(file.id) }
            }
            mark("xmark", label: "Remove \(file.name)") { onRemove(file.id) }
        }
        .padding(.horizontal, SpotTokens.padding)
        .frame(height: SpotTokens.listRow)
        .background(SpotTheme.ink.opacity(SpotTheme.fill), in: shape)
        .overlay(alignment: .bottom) {
            if file.state == .coming { FormFileBar(id: file.id, pane: pane) }
        }
        .clipShape(shape)
    }

    private func mark(_ symbol: String, label: String, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol)
                .font(SpotType.detail)
                .modifier(SpotSecondaryText())
                .frame(width: SpotTokens.partSymbolWidth, height: SpotTokens.listRow)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct FormFileSize: View {
    let file: FormFile
    let pane: FormPane

    var body: some View {
        let size = file.size.formatted(.byteCount(style: .file))
        Text(file.state == .coming ? "\(Int((pane.shares[file.id] ?? 0) * 100))% of \(size)" : size)
            .monospacedDigit()
    }
}

private struct FormFileBar: View {
    let id: FormFile.ID
    let pane: FormPane

    var body: some View {
        SpotTheme.accent
            .frame(height: SpotTokens.focusGap)
            .scaleEffect(x: pane.shares[id] ?? 0, anchor: .leading)
            .accessibilityHidden(true)
    }
}
