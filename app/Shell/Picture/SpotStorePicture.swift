import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotStorePicture {
    static func run(path: String, place: String?, spot: String?, review: String?, sample: String?, isSheet: Bool, add: String?, link: String?, isLight: Bool) -> Never {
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
                guard let page = store.page else { fail("\(name(of: store.place)) has no spot \(spot).") }
                if let sample {
                    guard let index = page.samples.forms.firstIndex(where: { [sample, "\(sample).frame"].contains($0.sample.id) }) else { fail("\(spot) has no sample \(sample).") }
                    store.show(sample: index)
                }
                if isSheet {
                    store.show(form: .sheet)
                    guard store.shown.form == .sheet else { fail("This sample of \(spot) has no sheet.") }
                }
            }
            if let review {
                await store.install(review)
                guard store.ask != nil else { fail("Openspot has no review of \(review) to show.") }
            }
            if let add {
                let kind = StoreAddKind.allCases.first { "\($0)" == add }
                draw(StoreAddSheet(store: store, isShown: .constant(true), kind: kind, link: link ?? ""), to: path, isLight: isLight)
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
