import OpenspotCore
import SwiftUI

extension EnvironmentValues {
    @Entry var keepsIcons = false
}

struct KeptIcon<Icon: View>: View {
    let subject: AnyHashable
    let side: CGFloat
    @ViewBuilder let icon: Icon
    @Environment(\.keepsIcons) private var keepsIcons

    var body: some View {
        if keepsIcons {
            KeptIconPicture(subject: subject, side: side, icon: icon)
        } else {
            icon
        }
    }
}

private struct KeptIconPicture<Icon: View>: View {
    let subject: AnyHashable
    let side: CGFloat
    let icon: Icon
    @Environment(\.self) private var environment
    @Environment(\.scrollRest) private var rest
    @Environment(\.spotLoads) private var outer
    @State private var drawn: (key: KeptPictures.Key, image: CGImage)?
    @State private var loads = StillLoads()

    var body: some View {
        let key = KeptPictures.Key(subject: subject, side: side, theme: ObjectIdentifier(SpotTheme.loaded), scheme: environment.colorScheme, contrast: environment.colorSchemeContrast, scale: environment.displayScale)
        if let image = drawn?.key == key ? drawn?.image : KeptPictures.shared.picture(key) {
            Image(decorative: image, scale: key.scale)
                .padding(-SpotTokens.pageTileShadowReach)
                .frame(width: side, height: side)
        } else {
            let _ = loads.report(to: outer)
            icon
                .environment(\.spotLoads, loads)
                .task(id: key) {
                    await loads.settled()
                    await rest?.still()
                    guard !Task.isCancelled, let image = KeptPictures.shared.draw(icon, key: key, environment: environment) else { return }
                    drawn = (key, image)
                }
        }
    }
}
