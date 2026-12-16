import OpenspotCore
import SwiftUI

struct NoteFace: View {
    let model: SpotsModel
    let note: PanelNote
    let isCurrent: Bool

    private var showsKeys: Bool {
        isCurrent && model.isOnNotes && model.openSheetID == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpotType.lineGap) {
            HStack(spacing: SpotTokens.placeGap) {
                Text(note.sender ?? PanelNote.noSender).lineLimit(1)
                Spacer(minLength: 0)
                NoteTime(note: note, isCurrent: isCurrent)
            }
            .font(SpotType.detail)
            .modifier(SpotSecondaryText())
            Text(note.title)
                .font(SpotType.title)
                .modifier(SpotInk())
                .lineLimit(1)
                .padding(.top, SpotTokens.noteTitleGap)
            if let detail = note.detail {
                Text(detail)
                    .font(SpotType.detail)
                    .modifier(SpotSecondaryText())
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            HStack(spacing: SpotTokens.placeGap) {
                if note.isNews {
                    NoteButton(title: "Dismiss", key: ActionKey(name: "backspace"), isStrong: false, showsKey: showsKeys) { model.closeNote(note.id) }
                } else if note.isQuestion {
                    NoteButton(title: "Answer…", key: ActionKey(name: "return"), isStrong: true, showsKey: showsKeys) { model.openNote() }
                } else {
                    ForEach(note.buttons) { button in
                        NoteButton(title: button.title, key: button.key, isStrong: button.isMain, showsKey: showsKeys, isNarrow: note.buttons.count > 2) { model.answer(note.id, pressing: button.id) }
                    }
                }
            }
        }
        .padding(SpotTokens.padding)
        .frame(width: SpotTokens.width(columns: model.notePlace.size.columns), height: SpotTokens.height(rows: model.notePlace.size.rows), alignment: .topLeading)
    }
}

private struct NoteTime: View {
    let note: PanelNote
    let isCurrent: Bool
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        if isCurrent, isShown, !note.isNews {
            TimelineView(.periodic(from: note.raised, by: 60)) { Text(note.timeLeft(at: $0.date)).fixedSize() }
        }
    }
}

private struct NoteButton: View {
    let title: String
    let key: ActionKey?
    let isStrong: Bool
    let showsKey: Bool
    var isNarrow = false
    let action: () -> Void
    @Environment(\.spotSurfaceEdge) private var surface

    var body: some View {
        let shape = SpotRoundShape(surface.inner())
        Button(action: action) {
            Text(title)
                .font(SpotType.body.weight(.medium))
                .lineLimit(1)
                .padding(.leading, isNarrow ? SpotTokens.noteNarrowInset : SpotTokens.noteKeyRoom)
                .padding(.trailing, isNarrow && key == nil ? SpotTokens.noteNarrowInset : isNarrow ? SpotTokens.noteNarrowKeyRoom : SpotTokens.noteKeyRoom)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    if let key {
                        SpotButtonKey(label: key.label)
                            .padding(.trailing, isNarrow ? SpotTokens.noteNarrowKeyInset : SpotTokens.placeGap)
                            .spotShown(showsKey)
                            .accessibilityHidden(true)
                    }
                }
                .frame(height: SpotTokens.noteButton)
                .spotFill(isSolid: isStrong, otherwise: SpotTheme.ink.opacity(SpotTheme.selectedFill), in: shape)
                .spotHover(isOnSolid: isStrong, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
    }
}
