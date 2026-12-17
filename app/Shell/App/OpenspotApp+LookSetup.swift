import AppKit
import OpenspotCore

extension OpenspotApp: LookSetup {
    var pictureLabels: @Sendable (URL) async -> [String: Double] {
        let labels = SpotMac().mac.pictureLabels
        return { await labels?($0) ?? [:] }
    }

    var pictureLift: @Sendable (URL, URL) async -> Bool {
        { await SpotPictureLift.lift($0, to: $1) }
    }

    func show(_ skin: Skin, on id: String) {
        SpotSkinCoat.shared.show(skin, on: id)
    }

    func warm(_ skin: Skin, cards: [String: Skin?]) async {
        await SpotSkinCoat.shared.warm(skin, spots: cards)
    }

    func keepWornPictures() {
        SpotSkinPictures.shared.keep(only: SpotSkinCoat.shared.skin?.atlas)
    }
}
