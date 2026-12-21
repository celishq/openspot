import OpenspotCore
import SwiftUI

protocol AccountStep: View {
    var step: SettingsAccountSheet.Step? { get nonmutating set }
}

extension AccountStep {
    func title(_ title: String, _ line: String) -> some View {
        DialogHead(title: title, line: line, symbol: SettingsPage.Section.account.symbol, color: SpotTheme.settings(.account))
    }

    func buttons<Leading: View, Main: View>(@ViewBuilder leading: () -> Leading = { EmptyView() }, cancel: String? = "Cancel", @ViewBuilder _ main: () -> Main) -> some View {
        DialogFoot(leading: leading) {
            if let cancel {
                Button(cancel) { step = nil }
                    .keyboardShortcut(.cancelAction)
            }
            main()
                .buttonStyle(.dialogMain)
                .keyboardShortcut(.defaultAction)
        }
    }
}
