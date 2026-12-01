import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotStorePicture {
    static func run(path: String, place: String?, spot: String?, review: String?, isTrying: Bool, add: String?, link: String?, isLight: Bool) -> Never {
        SpotPicture.start(isLight: isLight)
        let store = Store(places: .standard)
        let model = SpotsModel(host: SpotQuietHost.shared, runs: SpotRuns())
        Task { @MainActor in
            await store.read()
            if let place {
                guard let chosen = store.placesInOrder.first(where: { name(of: $0) == place }) else {
                    fail("The Store has no place \(place). Name My spots or a source, such as Openspot.")
                }
                store.choose(chosen)
            }
            if let spot {
                await store.open(spot)
                guard store.page != nil else { fail("\(name(of: store.place)) has no spot \(spot).") }
            }
            if let review {
                await store.install(review)
                guard store.ask != nil else { fail("Openspot has no review of \(review) to show.") }
            }
            if let add {
                let kind = StoreAddKind.allCases.first { "\($0)" == add }
                draw(StoreAddSheet(store: store, isShown: .constant(true), kind: kind, link: link ?? ""), to: path, isLight: isLight)
            } else if isTrying {
                guard let page = store.page, let output = await SpotSample.output(of: page.spot, runsScript: page.runsSample, runs: model.runs) else {
                    fail("\(spot ?? "") has no sample data to try.")
                }
                let sample = StoreSample(id: page.id, output: output)
                draw(StoreTry(model: model, spot: page.spot, output: sample.output, hasSheet: sample.hasSheet) {}, to: path, isLight: isLight)
            } else {
                draw(StoreView(store: store, model: model), to: path, isLight: isLight)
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
