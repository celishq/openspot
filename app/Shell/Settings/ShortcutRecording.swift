import OpenspotCore
import SwiftUI

struct ShortcutRecording: ViewModifier {
    let book: SettingsBook
    @State private var shakeWatch: SpotShakeWatch?

    func body(content: Content) -> some View {
        content
            .onChange(of: book.recording == nil) { _, isIdle in
                HotKey.pause(!isIdle)
                shakeWatch?.stop()
                shakeWatch = isIdle ? nil : SpotShakeWatch { [book] in book.recordShake() }
            }
            .onDisappear {
                HotKey.pause(false)
                shakeWatch?.stop()
                shakeWatch = nil
            }
    }
}
