import OpenspotCore
import SwiftUI

struct FormFilesView: View {
    let field: ItemForm.Field
    let value: String
    let files: [FormFile]
    let sends: FileSends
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
                    .lineLimit(1)
                    .truncationMode(.middle)
                Group {
                    if let failure = file.failure {
                        Text(failure)
                            .foregroundStyle(SpotTheme.bad)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        FormFileSize(file: file, sends: sends)
                            .modifier(SpotSecondaryText())
                    }
                }
                .font(SpotType.detail)
            }
            Spacer(minLength: 0)
            if file.failure != nil {
                mark("arrow.clockwise", label: "Try again to send \(file.name)") { onResend(file.id) }
            }
            mark("xmark", label: "Remove \(file.name)") { onRemove(file.id) }
        }
        .padding(.horizontal, SpotTokens.padding)
        .frame(height: SpotTokens.formFileHeight(file))
        .background(SpotTheme.ink.opacity(SpotTheme.fill), in: shape)
        .overlay(alignment: .bottom) {
            if file.state == .coming { FormFileBar(id: file.id, sends: sends) }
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
    let sends: FileSends

    var body: some View {
        let size = file.size.formatted(.byteCount(style: .file))
        Text(file.state == .coming ? "\(Int((sends.share(of: file.id)) * 100))% of \(size)" : size)
            .monospacedDigit()
    }
}

private struct FormFileBar: View {
    let id: FormFile.ID
    let sends: FileSends

    var body: some View {
        SpotTheme.accent
            .frame(height: SpotTokens.focusGap)
            .scaleEffect(x: sends.share(of: id), anchor: .leading)
            .accessibilityHidden(true)
    }
}
