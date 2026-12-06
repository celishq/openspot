import OpenspotCore
import SwiftUI

struct SettingsNoteView: View {
    let book: SettingsBook

    var body: some View {
        let note = book.note
        Group {
            if let note {
                Text(note.words)
                    .font(SpotType.settingsLine)
                    .padding(.horizontal, SpotTokens.settingsNotePadding)
                    .padding(.vertical, SpotTokens.settingsLineGap)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(SpotTheme.settingsRim), lineWidth: SpotTokens.settingsRim))
                    .padding(.bottom, SpotTokens.settingsNotePadding)
                    .transition(.opacity)
                    .task(id: note.id) {
                        try? await Task.sleep(for: .seconds(MotionTokens.noteHold), tolerance: .seconds(MotionTokens.noteHold / 4))
                        book.dropNote(note.id)
                    }
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .animation(SpotMotion.fade(isShown: note != nil), value: note?.id)
        .allowsHitTesting(false)
    }
}
