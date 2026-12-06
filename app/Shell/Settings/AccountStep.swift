import OpenspotCore
import SwiftUI

protocol AccountStep: View {
    var step: SettingsAccountSheet.Step? { get nonmutating set }
}

extension AccountStep {
    func title(_ title: String, _ line: String) -> some View {
        SettingsSheetTitle(title: title, line: line)
    }

    func buttons<Leading: View, Main: View>(@ViewBuilder leading: () -> Leading = { EmptyView() }, cancel: String = "Cancel", @ViewBuilder _ main: () -> Main) -> some View {
        HStack(spacing: SpotTokens.settingsRowGap) {
            leading()
            Spacer()
            Button(cancel) { step = nil }
                .keyboardShortcut(.cancelAction)
            main()
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
        .padding(.top, SpotTokens.settingsSheetTop)
    }
}
