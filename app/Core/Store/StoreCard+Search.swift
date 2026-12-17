import Foundation

extension StoreCard {
    func readSearchText() -> SearchText {
        let readme = Readme.read(at: Readme.url(beside: spot.url)).components(separatedBy: "\n\n").first { !$0.hasPrefix("#") } ?? ""
        let about = [readme] + spot.commands.compactMap(\.title) + spot.offeredActions.map(\.action.title) + spot.settings.map(\.title)
        return SearchText(title: spot.name, subtitle: spot.subtitle, keywords: spot.keywords, about: about)
    }
}
