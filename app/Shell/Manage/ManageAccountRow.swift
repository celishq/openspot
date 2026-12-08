import OpenspotCore
import SwiftUI

struct ManageAccountRow: View {
    let model: SpotsModel
    let isPicked: Bool

    var body: some View {
        let book = model.settingsBook
        let account = book.account?.signedIn == true ? book.account : nil
        let handle = account?.handle.map { AccountHandle($0)?.name ?? $0 }
        HStack(spacing: SpotTokens.settingsGroupGap) {
            SettingsAvatar(side: SpotTokens.manageAvatar, key: account?.id, chop: book.author?.chop ?? .plain)
            VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
                Text(account == nil ? "Sign in" : handle ?? "Account")
                    .font(SpotType.strong)
                    .lineLimit(1)
                Text(account == nil ? "To publish spots" : handle.map { "@\($0)" } ?? "Signed in")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.primary))
        .padding(SpotTokens.manageRowPadding)
        .background(isPicked ? SpotTheme.settingsSelection : .clear, in: SpotRoundShape(radius: SpotTokens.manageRowRadius))
        .contentShape(Rectangle())
        .onTapGesture { model.open(place: .account) }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Account")
    }
}
