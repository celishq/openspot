import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotStorePicture {
    static func run(path: String, scene: StoreScene) -> Never {
        SpotPicture.start(isLight: scene.isLight)
        let store = Store(places: .standard)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        Task { @MainActor in
            await store.read()
            if let place = scene.place {
                guard let chosen = store.placesInOrder.first(where: { name(of: $0) == place }) else {
                    fail("The Store has no place \(place). Name My spots or a source, such as Openspot.")
                }
                store.choose(chosen)
            }
            if let spot = scene.spot {
                await store.open(spot)
                guard let page = store.page else { fail("\(name(of: store.place)) has no spot \(spot).") }
                if let sample = scene.sample {
                    guard let index = page.samples.forms.firstIndex(where: { $0.sample.isNamed(sample) }) else { fail("\(spot) has no sample \(sample).") }
                    store.show(sample: index)
                }
                if scene.isSheet {
                    store.show(form: .sheet)
                    guard store.shown.form == .sheet else { fail("This sample of \(spot) has no sheet.") }
                }
            }
            if let review = scene.review {
                await store.install(review)
                guard store.ask != nil else { fail("Openspot has no review of \(review) to show.") }
            }
            if let add = scene.add {
                let kind = StoreAddKind.allCases.first { "\($0)" == add }
                draw(StoreAddSheet(store: store, isShown: .constant(true), kind: kind, link: scene.link ?? ""), to: path, isLight: scene.isLight)
            } else {
                draw(StoreView(store: store, model: model), to: path, isLight: scene.isLight)
            }
        }
        NSApplication.shared.run()
        exit(0)
    }

    private static func name(of place: StorePlace) -> String {
        place.source?.name ?? "My spots"
    }

    private static func fail(_ reason: String) -> Never {
        FileHandle.standardError.write(Data("\(reason)\n".utf8))
        exit(1)
    }

    private static func draw(_ view: some View, to path: String, isLight: Bool) {
        PagePicture.save(SpotSheetWindow.make(pages: "Store", name: "store-picture", content: PagePicture.still(view)), to: path, isLight: isLight)
    }
}
