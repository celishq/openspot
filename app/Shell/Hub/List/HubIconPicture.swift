import OpenspotCore
import SwiftUI

struct HubIconPicture: View {
    let model: SpotsModel
    let kind: HubListItem.Kind
    let side: CGFloat
    @Environment(\.self) private var environment
    @Environment(\.scrollRest) private var rest
    @State private var drawn: (key: String, image: CGImage)?
    @State private var loads = StillLoads()

    var body: some View {
        let key = "\(Self.key(of: kind))|\(ObjectIdentifier(SpotTheme.loaded).hashValue)|\(side)|\(environment.colorScheme)|\(environment.colorSchemeContrast)|\(environment.displayScale)"
        let image = drawn?.key == key ? drawn?.image : HubIconPictures.shared.picture(key)
        Group {
            if let image {
                Image(decorative: image, scale: environment.displayScale)
                    .padding(-SpotTokens.pageTileShadowReach)
            } else {
                HubItemIcon(model: model, kind: kind, side: side)
                    .environment(\.spotLoads, loads)
                    .task(id: key) {
                        await loads.settled()
                        await rest?.still()
                        guard !Task.isCancelled, let image = HubIconPictures.shared.draw(HubItemIcon(model: model, kind: kind, side: side), key: key, side: side, environment: environment) else { return }
                        drawn = (key, image)
                    }
            }
        }
        .frame(width: side, height: side)
    }

    private static func key(of kind: HubListItem.Kind) -> String {
        switch kind {
        case .page(let section): "page:\(section)"
        case .spot(let spot), .store(let spot): "spot:\(spot.id):\(spot.symbol):\(String(describing: spot.icon))"
        case .row(let row): "row:\(row.icon):\(row.spot):\(String(describing: row.section))"
        }
    }
}
